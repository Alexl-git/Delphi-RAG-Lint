unit DRagLint.FieldRepo.NameSuggest;

{ drag-lint 2.14 -- lane SUGGEST315: a first caption and width for a column that has none, taken from the columns of the same
  name in other tables. A column name only SUGGESTS a value: nothing is inherited or shared, nothing is written that nobody
  chose, and formats are never suggested. NameSuggestions is the rule and does no I/O; the rest reads and writes the repository. }

interface

uses
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.ChangeSet;

type
  /// <summary>What is suggested. Formats are left out on purpose: of all properties they agree least between tables.</summary>
  TNsProp = (nspCaption, nspWidth);
  /// <summary>A set of them.</summary>
  TNsProps = set of TNsProp;

  /// <summary>One data column of a table, as the repository holds it.</summary>
  TNsColumn = record
    /// <summary>Table name.</summary>
    TableName: string;
    /// <summary>Column name.</summary>
    FieldName: string;
    /// <summary>Type, sub type, scale and length of a text; '' = the repository does not know the type.</summary>
    TypeKey: string;
    /// <summary>The caption as stored.</summary>
    Caption: string;
    /// <summary>The display width; 0 = none.</summary>
    Width: Integer;
    /// <summary>Properties somebody decided already, an empty value included: they get no suggestion.</summary>
    Decided: TNsProps;
    /// <summary>A view: it repeats a table, so it is no evidence. It can get a suggestion.</summary>
    IsView: Boolean;
  end;

  /// <summary>One value a column can take.</summary>
  TNsRow = record
    /// <summary>1-based id in its plan; what --select names.</summary>
    Id: Integer;
    /// <summary>The table and the column without a value.</summary>
    TableName: string;
    /// <summary>The column.</summary>
    FieldName: string;
    /// <summary>Caption or width.</summary>
    Prop: TNsProp;
    /// <summary>The stored value it replaces: empty, 0, or the column name.</summary>
    OldValue: string;
    /// <summary>The value.</summary>
    Value: string;
    /// <summary>The other tables whose column of this name and type has the value, in name order.</summary>
    Tables: TArray<string>;
    /// <summary>The other tables that have the value on a column of this name but of another type.</summary>
    OtherTypeTables: TArray<string>;
    /// <summary>How many different values the other tables have for this column and property.</summary>
    ValueCount: Integer;
    /// <summary>True = at least two tables agree and none differs. False = the value is only shown.</summary>
    Offer: Boolean;
    /// <summary>The column of DL_FIELDS_INFO.</summary>
    /// <returns>DISPLAY_LABEL or DISPLAY_WIDTH.</returns>
    function PropName: string;
    /// <summary>The same text for all values of one column and property: only one of them can be chosen.</summary>
    /// <returns>`TABLE|FIELD|PROPERTY`.</returns>
    function Choice: string;
    /// <summary>Why the value is offered or only shown, with the tables.</summary>
    /// <returns>One line; a long list of tables is cut with the number of the rest.</returns>
    function Note: string;
    /// <summary>The row as a change: an update, never checked.</summary>
    /// <returns>For the text of the plan and for SelectChanges.</returns>
    function Change: TFrChange;
  end;

  /// <summary>Which rows are wanted.</summary>
  TNsFilter = record
    /// <summary>Tables to fill; nil = all. Evidence comes from every table whatever is given here.</summary>
    Tables: TArray<string>;
    /// <summary>Columns to fill; nil = all.</summary>
    Fields: TArray<string>;
    /// <summary>Leave out what is only shown.</summary>
    OffersOnly: Boolean;
  end;

  /// <summary>One value --undo looks at.</summary>
  TNsUndo = record
    /// <summary>`TABLE|FIELD|PROPERTY`.</summary>
    Key: string;
    /// <summary>The accepted value.</summary>
    Value: string;
    /// <summary>True = the value is still the accepted one and is taken back; False = it was changed since and stays.</summary>
    TakenBack: Boolean;
  end;

const
  /// <summary>DL_FIELD_PROVENANCE.ORIGIN_KIND of an accepted suggestion.</summary>
  NS_ORIGIN_KIND = 'name';

/// <summary>The rule: values for the columns that have none, from the columns of the same name in other tables.</summary>
/// <param name="pColumns">Every data column of the repository.</param>
/// <param name="pFilter">Which columns to fill.</param>
/// <returns>Rows by table, column, property; the values of one column by number of tables. Ids count from 1.</returns>
/// <remarks>A value is offered when at least two other tables have it on a column of the same type and none differs. For a caption a
/// table with another type counts as differing too: what a column is called does not depend on its type. A width of another type
/// says nothing about this one. No evidence: a caption that is empty, the column name in any case, a placeholder (`ZZ`, `Label12`,
/// `N/A`), a width of 0, a view. A column that has a value, or whose value somebody decided, gets no row. Pure.</remarks>
function NameSuggestions(const pColumns: TArray<TNsColumn>; const pFilter: TNsFilter): TArray<TNsRow>;

/// <summary>Reads the data columns of a repository.</summary>
/// <param name="pRepo">Open repository of any schema version; only SELECTs run.</param>
/// <returns>Tables and views; no memory tables (`@...`), no calculated, lookup or graphical entries.</returns>
function ReadNameColumns(pRepo: TFDConnection): TArray<TNsColumn>;

/// <summary>The id of a plan: it changes with every row, value and table list.</summary>
/// <param name="pRows">The rows.</param>
/// <returns>SHA-1 in lower case.</returns>
function NameSuggestPlanId(const pRows: TArray<TNsRow>): string;

/// <summary>The rows a --select file names.</summary>
/// <param name="pRows">The plan.</param>
/// <param name="pPlanId">Its id; the file has to carry it in a `# plan` line.</param>
/// <param name="pLines">The lines of the file: ids, or `all` for every OFFERED value.</param>
/// <returns>In plan order.</returns>
/// <exception cref="EFrChangeSetError">No plan line or that of another plan, an unknown id, a line that is no id, or two values
/// for one column and property.</exception>
function SelectNameRows(const pRows: TArray<TNsRow>; const pPlanId: string; const pLines: TArray<string>): TArray<TNsRow>;

/// <summary>Writes chosen values and where each came from, in one transaction, after a text backup beside the repository.</summary>
/// <param name="pRepo">Repository open for writing.</param>
/// <param name="pRepoPath">Its file.</param>
/// <param name="pRows">The chosen rows; nil = nothing is written and no backup is made.</param>
/// <param name="pPlanId">The plan they are from.</param>
/// <returns>The backup file; '' = nothing written.</returns>
/// <exception cref="ERepoError">The repository is older than schema 10, which has the table for the source of a value.</exception>
/// <remarks>The source is one DL_FIELD_PROVENANCE row per value: ORIGIN_KIND `name`, ORIGIN the tables, VOTES their number, the value
/// before. From then on the value is the column's own; later changes in the other tables do not touch it.</remarks>
function ApplyNameSuggestions(pRepo: TFDConnection; const pRepoPath: string; const pRows: TArray<TNsRow>;
  const pPlanId: string): string;

/// <summary>Takes the last run of ApplyNameSuggestions back; called again, the one before it.</summary>
/// <param name="pRepo">Repository; open for writing unless pDryRun.</param>
/// <param name="pRepoPath">Its file.</param>
/// <param name="pDryRun">Only say what would be done.</param>
/// <param name="pBackup">The text backup made first; '' = nothing written.</param>
/// <returns>One entry per value of the run; nil = there is no run to take back.</returns>
/// <remarks>A value changed since then stays; its source row goes in both cases, because the value no longer comes from a name.</remarks>
function UndoNameSuggestions(pRepo: TFDConnection; const pRepoPath: string; pDryRun: Boolean; out pBackup: string): TArray<TNsUndo>;

/// <summary>What to say after a run that brought new columns into the repository.</summary>
/// <param name="pRepo">Open repository, after the run.</param>
/// <param name="pChanges">The changes that were written; only inserts of DL_FIELDS_INFO count.</param>
/// <returns>One line that names the command, or '' when no new column has an offered value.</returns>
function NameSuggestionHint(pRepo: TFDConnection; const pChanges: TArray<TFrChange>): string;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.DateUtils,
  System.Variants,
  System.Hash,
  System.RegularExpressions,
  System.Generics.Collections,
  System.Generics.Defaults,
  Data.DB,
  FireDAC.Stan.Param,
  DRagLint.Sql.WideBind,
  DRagLint.FieldRepo.CaptionRule,
  DRagLint.FieldRepo.Schema, // dl:unit DRagLint.FieldRepo.Schema accepted -- table names and schema version are the repository's own constants
  DRagLint.FieldRepo.TextBackup;

const
  PROP_NAMES: array[TNsProp] of string = ('DISPLAY_LABEL', 'DISPLAY_WIDTH');
  COL_TABLE = 'TABLE_NAME';
  COL_FIELD = 'FIELD_NAME';
  FIELDS_TARGET = 'DL_FIELDS_INFO ';
  KEY_SEP = '|';
  HOME_PREFIX = '@';
  MIN_TABLES = 2;      // tables that must agree
  NOTE_TABLES = 8;     // tables a note names
  ORIGIN_LENGTH = 255; // DL_FIELD_PROVENANCE.ORIGIN
  KIND_DATA = 1;
  FB_CHAR = 14;
  FB_VARCHAR = 37;
  PLAN_MARK = '# plan ';
  SELECT_ALL = 'all';
  DECIDED_OWNER = 'owner';
  STAMP_FORMAT = 'yyyy"-"mm"-"dd"T"hh":"nn":"ss"."zzz"Z"';
  BACKUP_STAMP = 'yyyymmdd-hhnnss-zzz';
  PAT_NOT_APPLICABLE = '^[\s,.;:()-]*(?:n/a|none|\?+)[\s,.;:()-]*$';
  SQL_FIELDS = 'SELECT * FROM "DL_FIELDS_INFO"';
  SQL_TABLES = 'SELECT "TABLE_NAME" FROM "DL_TABLES_INFO"';
  SQL_DECIDED = 'SELECT "TABLE_NAME", "FIELD_NAME", "PROPERTY" FROM "DL_FIELD_PROVENANCE"';
  { %s = one of PROP_NAMES. }
  SQL_UPDATE = 'UPDATE "DL_FIELDS_INFO" SET "%s" = :V WHERE "TABLE_NAME" = :T AND "FIELD_NAME" = :F';
  SQL_CURRENT = 'SELECT "%s" FROM "DL_FIELDS_INFO" WHERE "TABLE_NAME" = :T AND "FIELD_NAME" = :F';
  SQL_PROVENANCE = 'INSERT OR REPLACE INTO "DL_FIELD_PROVENANCE" ("TABLE_NAME", "FIELD_NAME", "PROPERTY", "VALUE", ' +
    '"ORIGIN_KIND", "ORIGIN", "VOTES", "ALTERNATIVES", "DECIDED_BY", "DECIDED_AT_UTC", "PREVIOUS_VALUE", "PLAN") ' +
    'VALUES (:T, :F, :P, :V, :OK, :O, :VO, :A, :D, :AT, :PV, :PL)';
  SQL_LAST_RUN = 'SELECT p.* FROM "DL_FIELD_PROVENANCE" p JOIN (SELECT "DECIDED_AT_UTC" AS D, "PLAN" AS L FROM "DL_FIELD_PROVENANCE" ' +
    'WHERE "ORIGIN_KIND" = :K ORDER BY "DECIDED_AT_UTC" DESC LIMIT 1) r ON p."DECIDED_AT_UTC" = r.D AND p."PLAN" = r.L ' +
    'WHERE p."ORIGIN_KIND" = :K2 ORDER BY p."TABLE_NAME", p."FIELD_NAME", p."PROPERTY"';
  SQL_DROP_PROVENANCE = 'DELETE FROM "DL_FIELD_PROVENANCE" WHERE "TABLE_NAME" = :T AND "FIELD_NAME" = :F AND "PROPERTY" = :P';

{ ---- the rows ---- }

function TNsRow.PropName: string;
begin
  Result := PROP_NAMES[Prop];
end;

function TNsRow.Choice: string;
begin
  Result := string.Join(KEY_SEP, [TableName, FieldName, PropName]);
end;

{ The tables with commas; more than NOTE_TABLES are counted. }
function TableList(const pTables: TArray<string>): string;
begin
  Result := string.Join(', ', Copy(pTables, 0, NOTE_TABLES));
  if Length(pTables) > NOTE_TABLES then
    Result := Result + Format(' and %d more', [Length(pTables) - NOTE_TABLES]);
end;

function TNsRow.Note: string;
begin
  if Offer then
    Exit(Format('offered: %d tables agree: %s', [Length(Tables), TableList(Tables)]));
  Result := 'only shown: ' + (if ValueCount > 1 then Format('one of %d different values; ', [ValueCount]) else '');
  if Tables <> nil then
    Result := Result + 'in ' + TableList(Tables);
  if OtherTypeTables <> nil then
    Result := Result + (if Tables = nil then '' else '; ') + 'with another type in ' + TableList(OtherTypeTables);
end;

function TNsRow.Change: TFrChange;
begin
  Result := Default(TFrChange);
  Result.Id := Id;
  Result.Op := fcoUpdate;
  Result.Target := FIELDS_TARGET + TableName + KEY_SEP + FieldName;
  Result.Prop := PropName;
  Result.OldValue := OldValue;
  Result.NewValue := Value;
end;

{ ---- the rule ---- }

{ What a column says to others about a property; '' = nothing. }
function Statement(const pColumn: TNsColumn; pProp: TNsProp): string;
begin
  if pProp = nspWidth then
    Exit(if pColumn.Width > 0 then pColumn.Width.ToString else '');
  Result := NormaliseCaption(pColumn.Caption);
  if SameText(Result, Trim(pColumn.FieldName)) or IsPlaceholderCaption(Result)
    or TRegEx.IsMatch(Result, PAT_NOT_APPLICABLE, [roIgnoreCase]) then
    Result := '';
end;

function NeedsValue(const pColumn: TNsColumn; pProp: TNsProp): Boolean;
begin
  if pProp in pColumn.Decided then
    Exit(False);
  Result := if pProp = nspWidth then pColumn.Width <= 0 else IsDefaultCaption(pColumn.FieldName, pColumn.Caption);
end;

{ The row of pRows with this value; a new one when there is none. }
function RowOf(pRows: TList<TNsRow>; const pTemplate: TNsRow; const pValue: string): Integer;
var
  VRow: TNsRow;
begin
  for Result := 0 to pRows.Count - 1 do
    if pRows[Result].Value = pValue then
      Exit;
  VRow := pTemplate;
  VRow.Value := pValue;
  Result := pRows.Add(VRow);
end;

{ Most tables of the same type first, then most tables, then the text. }
function CompareRows(const pLeft, pRight: TNsRow): Integer;
begin
  Result := Length(pRight.Tables) - Length(pLeft.Tables);
  if Result = 0 then
    Result := Length(pRight.OtherTypeTables) - Length(pLeft.OtherTypeTables);
  if Result = 0 then
    Result := CompareStr(pLeft.Value, pRight.Value);
end;

{ All values the other columns of this name have for one property of pColumn. }
function ValuesFor(const pColumn: TNsColumn; pProp: TNsProp; pNamesakes: TList<TNsColumn>): TArray<TNsRow>;
var
  VRows: TList<TNsRow>;
  VRow: TNsRow;
  VOther: TNsColumn;
  VText: string;
  VI, VDiffering: Integer;
begin
  VRow := Default(TNsRow);
  VRow.TableName := pColumn.TableName;
  VRow.FieldName := pColumn.FieldName;
  VRow.Prop := pProp;
  VRow.OldValue := if pProp = nspCaption then pColumn.Caption else '';
  VRows := TList<TNsRow>.Create(TComparer<TNsRow>.Construct(CompareRows));
  try
    for VOther in pNamesakes do
    begin
      VText := if VOther.IsView or SameText(VOther.TableName, pColumn.TableName) then '' else Statement(VOther, pProp);
      if VText = '' then
        Continue;
      VI := RowOf(VRows, VRow, VText);
      var VOne: TNsRow := VRows[VI];
      if (VOther.TypeKey <> '') and (VOther.TypeKey = pColumn.TypeKey) then
        VOne.Tables := VOne.Tables + [VOther.TableName]
      else
        VOne.OtherTypeTables := VOne.OtherTypeTables + [VOther.TableName];
      VRows[VI] := VOne;
    end;
    VRows.Sort;
    Result := VRows.ToArray;
  finally
    VRows.Free;
  end;
  if Result = nil then
    Exit;
  VDiffering := 0;
  for VI := 1 to High(Result) do
    if (pProp = nspCaption) or (Result[VI].Tables <> nil) then
      Inc(VDiffering);
  for VI := 0 to High(Result) do
    Result[VI].ValueCount := Length(Result);
  Result[0].Offer := (Length(Result[0].Tables) >= MIN_TABLES) and (VDiffering = 0);
  if Result[0].Offer then
    SetLength(Result, 1);
end;

function CompareColumns(const pLeft, pRight: TNsColumn): Integer;
begin
  Result := CompareText(pLeft.TableName, pRight.TableName);
  if Result = 0 then
    Result := CompareText(pLeft.FieldName, pRight.FieldName);
end;

function Wanted(const pName: string; const pList: TArray<string>): Boolean;
begin
  Result := (pList = nil) or MatchText(pName, pList);
end;

function NameSuggestions(const pColumns: TArray<TNsColumn>; const pFilter: TNsFilter): TArray<TNsRow>;
var
  VColumns: TArray<TNsColumn>;
  VColumn: TNsColumn;
  VNames: TObjectDictionary<string, TList<TNsColumn>>;
  VNamesakes: TList<TNsColumn>;
  VRows: TList<TNsRow>;
  VRow: TNsRow;
  VProp: TNsProp;
begin
  VColumns := Copy(pColumns);
  TArray.Sort<TNsColumn>(VColumns, TComparer<TNsColumn>.Construct(CompareColumns));
  VRows := nil;
  VNames := TObjectDictionary<string, TList<TNsColumn>>.Create([doOwnsValues]);
  try
    VRows := TList<TNsRow>.Create;
    for VColumn in VColumns do
    begin
      if not VNames.TryGetValue(UpperCase(VColumn.FieldName), VNamesakes) then
      begin
        VNamesakes := TList<TNsColumn>.Create;
        VNames.Add(UpperCase(VColumn.FieldName), VNamesakes);
      end;
      VNamesakes.Add(VColumn);
    end;
    for VColumn in VColumns do
    begin
      if not (Wanted(VColumn.TableName, pFilter.Tables) and Wanted(VColumn.FieldName, pFilter.Fields)) then
        Continue;
      for VProp := Low(TNsProp) to High(TNsProp) do
        if NeedsValue(VColumn, VProp) then
          for VRow in ValuesFor(VColumn, VProp, VNames[UpperCase(VColumn.FieldName)]) do
            if VRow.Offer or not pFilter.OffersOnly then
            begin
              var VNumbered: TNsRow := VRow;
              VNumbered.Id := VRows.Count + 1;
              VRows.Add(VNumbered);
            end;
    end;
    Result := VRows.ToArray;
  finally
    VRows.Free;
    VNames.Free;
  end;
end;

function NameSuggestPlanId(const pRows: TArray<TNsRow>): string;
var
  VRow: TNsRow;
  VText: TStringBuilder;
begin
  VText := TStringBuilder.Create;
  try
    for VRow in pRows do
      VText.Append(string.Join(#9, [VRow.Choice, VRow.OldValue, VRow.Value, BoolToStr(VRow.Offer), string.Join(KEY_SEP, VRow.Tables),
        string.Join(KEY_SEP, VRow.OtherTypeTables)])).Append(#10);
    Result := LowerCase(THashSHA1.GetHashString(VText.ToString));
  finally
    VText.Free;
  end;
end;

{ ---- the choice ---- }

procedure CheckPlanLine(const pLines: TArray<string>; const pPlanId: string);
var
  VLine: string;
  VFound: Boolean;
begin
  VFound := False;
  for VLine in pLines do
    if Trim(VLine).StartsWith(PLAN_MARK, True) then
    begin
      VFound := True;
      if not SameText(Trim(Trim(VLine).Substring(Length(PLAN_MARK))), pPlanId) then
        raise EFrChangeSetError.Create('the --select file has ' + QuotedStr(Trim(VLine)) + ', the plan is now ' + pPlanId +
          ': the repository or the filters changed since the dry run. Nothing written: run it again and choose again');
    end;
  if not VFound then
    raise EFrChangeSetError.Create('the --select file has no line ' + QuotedStr(PLAN_MARK + '<id>') +
      ': copy it from the dry run the ids are from. Nothing written');
end;

function SelectNameRows(const pRows: TArray<TNsRow>; const pPlanId: string; const pLines: TArray<string>): TArray<TNsRow>;
var
  VSet: TFrChangeSet;
  VLines: TArray<string>;
  VLine, VTaken: string;
  VRow: TNsRow;
  VChange: TFrChange;
begin
  CheckPlanLine(pLines, pPlanId);
  VSet := Default(TFrChangeSet);
  for VRow in pRows do
    VSet.Changes := VSet.Changes + [VRow.Change];
  VLines := nil;
  for VLine in pLines do
    if not SameText(Trim(VLine), SELECT_ALL) then
      VLines := VLines + [VLine]
    else
      for VRow in pRows do
        if VRow.Offer then
          VLines := VLines + [VRow.Id.ToString];
  Result := nil;
  VTaken := '';
  for VChange in SelectChanges(VSet, VLines) do // in plan order: the values of one column stand together
  begin
    VRow := pRows[VChange.Id - 1];
    if VRow.Choice = VTaken then
      raise EFrChangeSetError.CreateFmt('changes %d and %d are two values for %s: choose one. Nothing written',
        [Result[High(Result)].Id, VRow.Id, VTaken]);
    VTaken := VRow.Choice;
    Result := Result + [VRow];
  end;
end;

{ ---- reading ---- }

function IntOf(pField: TField): Integer;
begin
  Result := if (pField = nil) or pField.IsNull then 0 else pField.AsInteger;
end;

function TextOf(pField: TField): string;
begin
  Result := if pField = nil then '' else pField.AsString;
end;

{ The column of the current row; the columns a repository of an older schema lacks read as nothing. }
function ColumnOf(pQuery: TFDQuery): TNsColumn;
var
  VType, VLength: Integer;
begin
  Result := Default(TNsColumn);
  Result.TableName := pQuery.FieldByName(COL_TABLE).AsString;
  Result.FieldName := pQuery.FieldByName(COL_FIELD).AsString;
  Result.Caption := TextOf(pQuery.FindField(PROP_NAMES[nspCaption]));
  Result.Width := IntOf(pQuery.FindField(PROP_NAMES[nspWidth]));
  VType := IntOf(pQuery.FindField('FIELD_TYPE'));
  if VType = 0 then
    Exit;
  VLength := 0;
  if (VType = FB_CHAR) or (VType = FB_VARCHAR) then
  begin
    VLength := IntOf(pQuery.FindField('CHAR_LENGTH'));
    if VLength = 0 then
      VLength := IntOf(pQuery.FindField('FIELD_LENGTH'));
  end;
  Result.TypeKey := Format('%d/%d/%d/%d', [VType, IntOf(pQuery.FindField('FIELD_SUBTYPE')), IntOf(pQuery.FindField('FIELD_SCALE')),
    VLength]);
end;

{ TABLE|FIELD -> the properties with a provenance row. }
procedure ReadDecided(pRepo: TFDConnection; pDecided: TDictionary<string, TNsProps>);
var
  VQuery: TFDQuery;
  VKey: string;
  VProp: TNsProp;
  VProps: TNsProps;
begin
  if RepoSchemaVersion(pRepo) < REPO_SCHEMA_VERSION_PROVENANCE then
    Exit;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    VQuery.Open(SQL_DECIDED);
    while not VQuery.Eof do
    begin
      VKey := UpperCase(VQuery.Fields[0].AsString + KEY_SEP + VQuery.Fields[1].AsString);
      if not pDecided.TryGetValue(VKey, VProps) then
        VProps := [];
      for VProp := Low(TNsProp) to High(TNsProp) do
        if SameText(VQuery.Fields[2].AsString, PROP_NAMES[VProp]) then
          Include(VProps, VProp);
      pDecided.AddOrSetValue(VKey, VProps);
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

{ The tables the repository lists; empty = it does not know which names are views. }
procedure ReadTables(pRepo: TFDConnection; pTables: TDictionary<string, Boolean>);
var
  VQuery: TFDQuery;
begin
  if RepoSchemaVersion(pRepo) < REPO_SCHEMA_VERSION_REGEN then
    Exit;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    VQuery.Open(SQL_TABLES);
    while not VQuery.Eof do
    begin
      pTables.AddOrSetValue(UpperCase(VQuery.Fields[0].AsString), True);
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

function ReadNameColumns(pRepo: TFDConnection): TArray<TNsColumn>;
var
  VQuery: TFDQuery;
  VDecided: TDictionary<string, TNsProps>;
  VTables: TDictionary<string, Boolean>;
  VList: TList<TNsColumn>;
  VColumn: TNsColumn;
  VKind: TField;
begin
  VQuery := nil;
  VDecided := nil;
  VTables := nil;
  VList := TList<TNsColumn>.Create;
  try
    VDecided := TDictionary<string, TNsProps>.Create;
    ReadDecided(pRepo, VDecided);
    VTables := TDictionary<string, Boolean>.Create;
    ReadTables(pRepo, VTables);
    VQuery := TFDQuery.Create(nil);
    VQuery.Connection := pRepo;
    VQuery.Open(SQL_FIELDS);
    VKind := VQuery.FieldByName('FIELD_KIND');
    while not VQuery.Eof do
    begin
      VColumn := ColumnOf(VQuery);
      if (IntOf(VKind) <= KIND_DATA) and not VColumn.TableName.StartsWith(HOME_PREFIX) then
      begin
        VColumn.IsView := (VTables.Count > 0) and not VTables.ContainsKey(UpperCase(VColumn.TableName));
        if not VDecided.TryGetValue(UpperCase(VColumn.TableName + KEY_SEP + VColumn.FieldName), VColumn.Decided) then
          VColumn.Decided := [];
        VList.Add(VColumn);
      end;
      VQuery.Next;
    end;
    Result := VList.ToArray;
  finally
    VQuery.Free;
    VTables.Free;
    VDecided.Free;
    VList.Free;
  end;
end;

{ ---- writing ---- }

function BackupOf(pRepo: TFDConnection; const pRepoPath: string): string;
begin
  Result := pRepoPath + '.before-suggest-by-name-' + FormatDateTime(BACKUP_STAMP, Now) + '.txt';
  BackupRepository(pRepo, Result);
end;

procedure WriteValue(pRepo: TFDConnection; const pTable, pField: string; pProp: TNsProp; const pValue: Variant);
begin
  if pRepo.ExecSQL(Format(SQL_UPDATE, [PROP_NAMES[pProp]]), [pValue, pTable, pField], [ftWideMemo, ftWideString, ftWideString]) <> 1 then
    raise ERepoError.CreateFmt('%s|%s: the column is not in the repository', [pTable, pField]);
end;

function CurrentValue(pRepo: TFDConnection; const pTable, pField: string; pProp: TNsProp): Variant;
begin
  Result := ScalarWide(pRepo, Format(SQL_CURRENT, [PROP_NAMES[pProp]]), [pTable, pField]);
end;

procedure WriteOne(pRepo: TFDConnection; const pRow: TNsRow; const pStamp, pPlanId: string);
var
  VOld: Variant;
  VOrigin: string;
begin
  VOld := CurrentValue(pRepo, pRow.TableName, pRow.FieldName, pRow.Prop);
  VOrigin := Copy('the same column name in ' + TableList(pRow.Tables + pRow.OtherTypeTables), 1, ORIGIN_LENGTH);
  WriteValue(pRepo, pRow.TableName, pRow.FieldName, pRow.Prop, pRow.Value);
  pRepo.ExecSQL(SQL_PROVENANCE, [pRow.TableName, pRow.FieldName, pRow.PropName, pRow.Value, NS_ORIGIN_KIND, VOrigin,
    Length(pRow.Tables) + Length(pRow.OtherTypeTables), pRow.ValueCount, DECIDED_OWNER, pStamp, VOld, pPlanId],
    [ftWideString, ftWideString, ftWideString, ftWideMemo, ftWideString, ftWideString, ftInteger, ftInteger, ftWideString,
    ftWideString, ftWideMemo, ftWideString]);
end;

function ApplyNameSuggestions(pRepo: TFDConnection; const pRepoPath: string; const pRows: TArray<TNsRow>;
  const pPlanId: string): string;
var
  VRow: TNsRow;
  VStamp: string;
begin
  Result := '';
  if RepoSchemaVersion(pRepo) < REPO_SCHEMA_VERSION_PROVENANCE then
    raise ERepoError.CreateFmt('the repository is schema %d; writing needs schema %d (run repo migrate --apply first)',
      [RepoSchemaVersion(pRepo), REPO_SCHEMA_VERSION_PROVENANCE]);
  if pRows = nil then
    Exit;
  Result := BackupOf(pRepo, pRepoPath);
  VStamp := FormatDateTime(STAMP_FORMAT, TTimeZone.Local.ToUniversalTime(Now));
  pRepo.StartTransaction;
  try
    for VRow in pRows do
      WriteOne(pRepo, VRow, VStamp, pPlanId);
    pRepo.Commit;
  except
    pRepo.Rollback;
    raise;
  end;
end;

type
  { One provenance row of the run to take back. }
  TStored = record
    TableName, FieldName, Value: string;
    Prop: TNsProp;
    Previous: Variant;
  end;

{ The property of a provenance row. Its text comes from the file, so it is compared and never put into a statement. }
function StoredProp(const pText: string): TNsProp;
begin
  for Result := Low(TNsProp) to High(TNsProp) do
    if PROP_NAMES[Result] = pText then
      Exit;
  raise ERepoError.CreateFmt('DL_FIELD_PROVENANCE: the property "%s" is neither %s nor %s; nothing taken back',
    [pText, PROP_NAMES[nspCaption], PROP_NAMES[nspWidth]]);
end;

function LastRun(pRepo: TFDConnection): TArray<TStored>;
var
  VQuery: TFDQuery;
  VTable, VField, VProp, VValue, VPrevious: TField;
  VOne: TStored;
begin
  Result := nil;
  if RepoSchemaVersion(pRepo) < REPO_SCHEMA_VERSION_PROVENANCE then
    Exit;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    OpenWide(VQuery, SQL_LAST_RUN, [NS_ORIGIN_KIND, NS_ORIGIN_KIND]);
    VTable := VQuery.FieldByName(COL_TABLE);
    VField := VQuery.FieldByName(COL_FIELD);
    VProp := VQuery.FieldByName(REPO_COL_PROPERTY);
    VValue := VQuery.FieldByName(REPO_COL_PROV_VALUE);
    VPrevious := VQuery.FieldByName(REPO_COL_PREVIOUS_VALUE);
    while not VQuery.Eof do
    begin
      VOne.TableName := VTable.AsString;
      VOne.FieldName := VField.AsString;
      VOne.Prop := StoredProp(VProp.AsString);
      VOne.Value := VValue.AsString;
      VOne.Previous := VPrevious.AsVariant;
      Result := Result + [VOne];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

function UndoNameSuggestions(pRepo: TFDConnection; const pRepoPath: string; pDryRun: Boolean; out pBackup: string): TArray<TNsUndo>;
var
  VRun: TArray<TStored>;
  VI: Integer;
begin
  pBackup := '';
  VRun := LastRun(pRepo);
  SetLength(Result, Length(VRun));
  for VI := 0 to High(VRun) do
  begin
    Result[VI].Key := string.Join(KEY_SEP, [VRun[VI].TableName, VRun[VI].FieldName, PROP_NAMES[VRun[VI].Prop]]);
    Result[VI].Value := VRun[VI].Value;
    Result[VI].TakenBack := VarToStr(CurrentValue(pRepo, VRun[VI].TableName, VRun[VI].FieldName, VRun[VI].Prop)) = VRun[VI].Value;
  end;
  if pDryRun or (VRun = nil) then
    Exit;
  pBackup := BackupOf(pRepo, pRepoPath);
  pRepo.StartTransaction;
  try
    for VI := 0 to High(VRun) do
    begin
      if Result[VI].TakenBack then
        WriteValue(pRepo, VRun[VI].TableName, VRun[VI].FieldName, VRun[VI].Prop, VRun[VI].Previous);
      ExecWide(pRepo, SQL_DROP_PROVENANCE, [VRun[VI].TableName, VRun[VI].FieldName, PROP_NAMES[VRun[VI].Prop]]);
    end;
    pRepo.Commit;
  except
    pRepo.Rollback;
    raise;
  end;
end;

function NameSuggestionHint(pRepo: TFDConnection; const pChanges: TArray<TFrChange>): string;
var
  VChange: TFrChange;
  VNew: TDictionary<string, Boolean>;
  VFilter: TNsFilter;
  VRow: TNsRow;
  VKey: string;
  VCount: Integer;
begin
  Result := '';
  VCount := 0;
  VFilter := Default(TNsFilter);
  VFilter.OffersOnly := True;
  VNew := TDictionary<string, Boolean>.Create;
  try
    for VChange in pChanges do
      if (VChange.Op = fcoInsert) and VChange.Target.StartsWith(FIELDS_TARGET) then
        VNew.AddOrSetValue(UpperCase(VChange.Target.Substring(Length(FIELDS_TARGET))), True);
    if VNew.Count = 0 then
      Exit;
    for VRow in NameSuggestions(ReadNameColumns(pRepo), VFilter) do
    begin
      VKey := UpperCase(VRow.TableName + KEY_SEP + VRow.FieldName);
      if VNew.ContainsKey(VKey) then
        Inc(VCount);
    end;
  finally
    VNew.Free;
  end;
  if VCount > 0 then
    Result := Format('suggestions: other tables agree on %d captions or widths for the new columns; nothing is set. See and choose: ' +
      'drag-lint repo suggest-by-name', [VCount]);
end;

end.
