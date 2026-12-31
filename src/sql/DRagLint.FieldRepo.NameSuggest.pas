unit DRagLint.FieldRepo.NameSuggest;

{ drag-lint 2.14 -- lane SUGGEST315: a first caption and width for a column that has none, taken from the columns of the same
  name in other tables. A column name only SUGGESTS a value: nothing is inherited or shared, nothing is written that nobody
  chose, and a column name never suggests a format. NameSuggestions is the rule and does no I/O; the rest reads and writes the
  repository.
  2.18 -- lane DOMHELP318: DomainSuggestions, display format, edit format and alignment from the fields of the same domain. }

interface

uses
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.ChangeSet;

type
  /// <summary>What is suggested. A column NAME suggests caption and width only: of all properties formats agree least between
  /// tables. Formats and alignment are suggested from the fields of the same database DOMAIN.</summary>
  TNsProp = (nspCaption, nspWidth, nspDisplayFormat, nspEditFormat, nspAlignment);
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
    /// <summary>The database domain; '' = none.</summary>
    DomainName: string;
    /// <summary>The display format as stored; '' = none.</summary>
    DisplayFormat: string;
    /// <summary>The edit format; '' = none.</summary>
    EditFormat: string;
    /// <summary>The stored alignment as text; '' = none.</summary>
    Alignment: string;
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
    /// <summary>The property.</summary>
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
    /// <summary>True = the rule of its kind is met (NameSuggestions, DomainSuggestions). False = the value is only shown.</summary>
    Offer: Boolean;
    /// <summary>The domain the value comes from; '' = it comes from the column name.</summary>
    Domain: string;
    /// <summary>Domain rows: table fields of the domain that have the property, whatever the value.</summary>
    Stated: Integer;
    /// <summary>Domain rows: all table fields of the domain.</summary>
    DomainFields: Integer;
    /// <summary>Domain rows: table fields of the domain that have this value.</summary>
    Agreeing: Integer;
    /// <summary>The column of DL_FIELDS_INFO.</summary>
    /// <returns>DISPLAY_LABEL, DISPLAY_WIDTH, DISPLAY_FORMAT, EDIT_FORMAT or ALIGNMENT.</returns>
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

  /// <summary>Why a field of a domain gets no offered value.</summary>
  TNsReason = (nsrNoValue, nsrOneValue, nsrDiffer, nsrFewHaveOne);

  /// <summary>How many fields get no offered value for one reason.</summary>
  TNsRest = record
    /// <summary>The reason.</summary>
    Reason: TNsReason;
    /// <summary>Fields that miss at least one property for this reason.</summary>
    Fields: Integer;
    /// <summary>The line of the plan.</summary>
    /// <returns>E.g. `3 fields: ...`.</returns>
    function Line: string;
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
  /// <summary>The same for a value accepted from the fields of a domain.</summary>
  NS_ORIGIN_DOMAIN = 'domain';

/// <summary>The rule: values for the columns that have none, from the columns of the same name in other tables.</summary>
/// <param name="pColumns">Every data column of the repository.</param>
/// <param name="pFilter">Which columns to fill.</param>
/// <returns>Rows by table, column, property; the values of one column by number of tables. Ids count from 1.</returns>
/// <remarks>A value is offered when at least two other tables have it on a column of the same type and none differs. For a caption a
/// table with another type counts as differing too: what a column is called does not depend on its type. A width of another type
/// says nothing about this one. No evidence: a caption that is empty, the column name in any case, a placeholder (`ZZ`, `Label12`,
/// `N/A`), a width of 0, a view. A column that has a value, or whose value somebody decided, gets no row. Pure.</remarks>
function NameSuggestions(const pColumns: TArray<TNsColumn>; const pFilter: TNsFilter): TArray<TNsRow>;

/// <summary>The rule of the domain: display format, edit format and alignment for the fields that have none, from the other fields
/// of the same database domain.</summary>
/// <param name="pColumns">Every data column of the repository.</param>
/// <param name="pFilter">Which columns to fill.</param>
/// <returns>Rows by table, column, property; the values of one column by number of fields. Ids count from 1.</returns>
/// <remarks>A value is offered when at least two fields of the domain have the property, at least 80 % of them have this value and
/// at least half of the domain's fields have one; otherwise the values are only shown. A view is no evidence; a system domain
/// (RDB$...) belongs to one column and says nothing. A column that has a value, or whose value somebody decided, gets no row.
/// Pure.</remarks>
function DomainSuggestions(const pColumns: TArray<TNsColumn>; const pFilter: TNsFilter): TArray<TNsRow>; overload;

/// <summary>The same rows, and what is not offered, counted by reason.</summary>
/// <param name="pColumns">Every data column of the repository.</param>
/// <param name="pFilter">Which columns to fill.</param>
/// <param name="pRest">One entry per reason that occurs, in the order of TNsReason. A field counts once per reason; a field whose
/// properties fail for different reasons counts for each.</param>
/// <returns>As above.</returns>
function DomainSuggestions(const pColumns: TArray<TNsColumn>; const pFilter: TNsFilter;
  out pRest: TArray<TNsRest>): TArray<TNsRow>; overload;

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
/// before. A value of a domain row has ORIGIN_KIND `domain`, ORIGIN the domain and its tables, VOTES the fields that agree. From
/// then on the value is the column's own; later changes in the other tables do not touch it.</remarks>
function ApplyNameSuggestions(pRepo: TFDConnection; const pRepoPath: string; const pRows: TArray<TNsRow>;
  const pPlanId: string): string;

/// <summary>Takes the last run of ApplyNameSuggestions of one kind back; called again, the one before it.</summary>
/// <param name="pRepo">Repository; open for writing unless pDryRun.</param>
/// <param name="pRepoPath">Its file.</param>
/// <param name="pDryRun">Only say what would be done.</param>
/// <param name="pBackup">The text backup made first; '' = nothing written.</param>
/// <param name="pKind">NS_ORIGIN_KIND = the last run from column names, NS_ORIGIN_DOMAIN = from domains.</param>
/// <returns>One entry per value of the run; nil = there is no run to take back.</returns>
/// <remarks>A value changed since then stays; its source row goes in both cases, because the value is no longer the accepted one.</remarks>
function UndoNameSuggestions(pRepo: TFDConnection; const pRepoPath: string; pDryRun: Boolean; out pBackup: string;
  const pKind: string = NS_ORIGIN_KIND): TArray<TNsUndo>;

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
  PROP_NAMES: array[TNsProp] of string = ('DISPLAY_LABEL', 'DISPLAY_WIDTH', 'DISPLAY_FORMAT', 'EDIT_FORMAT', 'ALIGNMENT');
  COL_TABLE = 'TABLE_NAME';
  COL_FIELD = 'FIELD_NAME';
  FIELDS_TARGET = 'DL_FIELDS_INFO ';
  KEY_SEP = '|';
  HOME_PREFIX = '@';
  MIN_TABLES = 2;      // tables that must agree
  MIN_STATED = 2;      // fields of a domain that must have the property
  AGREE_PERCENT = 80;  // of those, so many must have the offered value
  STATED_PERCENT = 50; // of the domain's fields, so many must have the property
  PERCENT = 100;
  ALIGN_NONE = '-2';   // the old stored form of no alignment
  SYSTEM_DOMAIN = 'RDB$';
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
  if Domain <> '' then
    Exit(Format('%s: %d of %d values in domain %s agree, %d of %d fields have one: %s',
      [if Offer then 'offered' else 'only shown', Agreeing, Stated, Domain, Stated, DomainFields, TableList(Tables)]));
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
      for VProp := nspCaption to nspWidth do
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

{ ---- the rule of the domain ---- }

function TNsRest.Line: string;
const
  TEXTS: array[TNsReason] of string = ('no other field of the domain has a value', 'only one other field of the domain has a value',
    'the values in the domain differ (less than 80 % agree)', 'less than half of the fields of the domain have a value');
begin
  Result := Format('%d %s: %s', [Fields, if Fields = 1 then 'field' else 'fields', TEXTS[Reason]]);
end;

{ Why the first of pRows is not offered; nil = no other field has a value. }
function ReasonOf(const pRows: TArray<TNsRow>): TNsReason;
begin
  if pRows = nil then
    Exit(nsrNoValue);
  if pRows[0].Stated < MIN_STATED then
    Exit(nsrOneValue);
  Result := if pRows[0].Agreeing * PERCENT < pRows[0].Stated * AGREE_PERCENT then nsrDiffer else nsrFewHaveOne;
end;

function DomainStatement(const pColumn: TNsColumn; pProp: TNsProp): string;
begin
  case pProp of
    nspDisplayFormat: Result := pColumn.DisplayFormat;
    nspEditFormat: Result := pColumn.EditFormat;
  else
    Result := pColumn.Alignment;
  end;
end;

{ Most fields first, then the text. }
function CompareDomainRows(const pLeft, pRight: TNsRow): Integer;
begin
  Result := pRight.Agreeing - pLeft.Agreeing;
  if Result = 0 then
    Result := CompareStr(pLeft.Value, pRight.Value);
end;

{ All values the other fields of the domain have for one property of pColumn. }
function DomainValuesFor(const pColumn: TNsColumn; pProp: TNsProp; pFields: TList<TNsColumn>): TArray<TNsRow>;
var
  VRows: TList<TNsRow>;
  VRow, VOne: TNsRow;
  VOther: TNsColumn;
  VText: string;
  VI, VStated, VAll: Integer;
begin
  VRow := Default(TNsRow);
  VRow.TableName := pColumn.TableName;
  VRow.FieldName := pColumn.FieldName;
  VRow.Prop := pProp;
  VRow.Domain := pColumn.DomainName;
  VStated := 0;
  VAll := 0;
  VRows := TList<TNsRow>.Create(TComparer<TNsRow>.Construct(CompareDomainRows));
  try
    for VOther in pFields do
    begin
      if VOther.IsView then
        Continue;
      Inc(VAll);
      VText := DomainStatement(VOther, pProp);
      if VText = '' then
        Continue;
      Inc(VStated);
      VI := RowOf(VRows, VRow, VText);
      VOne := VRows[VI];
      Inc(VOne.Agreeing);
      if not MatchText(VOther.TableName, VOne.Tables) then
        VOne.Tables := VOne.Tables + [VOther.TableName];
      VRows[VI] := VOne;
    end;
    VRows.Sort;
    Result := VRows.ToArray;
  finally
    VRows.Free;
  end;
  for VI := 0 to High(Result) do
  begin
    Result[VI].ValueCount := Length(Result);
    Result[VI].Stated := VStated;
    Result[VI].DomainFields := VAll;
  end;
  if Result = nil then
    Exit;
  Result[0].Offer := (VStated >= MIN_STATED) and (Result[0].Agreeing * PERCENT >= VStated * AGREE_PERCENT)
    and (VStated * PERCENT >= VAll * STATED_PERCENT);
  if Result[0].Offer then
    SetLength(Result, 1);
end;

function DomainSuggestions(const pColumns: TArray<TNsColumn>; const pFilter: TNsFilter): TArray<TNsRow>;
var
  VRest: TArray<TNsRest>;
begin
  Result := DomainSuggestions(pColumns, pFilter, VRest);
end;

function DomainSuggestions(const pColumns: TArray<TNsColumn>; const pFilter: TNsFilter;
  out pRest: TArray<TNsRest>): TArray<TNsRow>;
var
  VValues: TArray<TNsRow>;
  VReasons: set of TNsReason;
  VReason: TNsReason;
  VCounts: array[TNsReason] of Integer;
  VOne: TNsRest;
  VColumns: TArray<TNsColumn>;
  VColumn: TNsColumn;
  VDomains: TObjectDictionary<string, TList<TNsColumn>>;
  VFields: TList<TNsColumn>;
  VRows: TList<TNsRow>;
  VRow: TNsRow;
  VProp: TNsProp;

  function HasDomain(const pColumn: TNsColumn): Boolean;
  begin
    Result := (pColumn.DomainName <> '') and not pColumn.DomainName.StartsWith(SYSTEM_DOMAIN, True);
  end;

begin
  VColumns := Copy(pColumns);
  TArray.Sort<TNsColumn>(VColumns, TComparer<TNsColumn>.Construct(CompareColumns));
  VRows := nil;
  FillChar(VCounts, SizeOf(VCounts), 0);
  VDomains := TObjectDictionary<string, TList<TNsColumn>>.Create([doOwnsValues]);
  try
    VRows := TList<TNsRow>.Create;
    for VColumn in VColumns do
      if HasDomain(VColumn) then
      begin
        if not VDomains.TryGetValue(UpperCase(VColumn.DomainName), VFields) then
        begin
          VFields := TList<TNsColumn>.Create;
          VDomains.Add(UpperCase(VColumn.DomainName), VFields);
        end;
        VFields.Add(VColumn);
      end;
    for VColumn in VColumns do
    begin
      if not (HasDomain(VColumn) and Wanted(VColumn.TableName, pFilter.Tables) and Wanted(VColumn.FieldName, pFilter.Fields)) then
        Continue;
      VReasons := [];
      for VProp := nspDisplayFormat to nspAlignment do
        if not (VProp in VColumn.Decided) and (DomainStatement(VColumn, VProp) = '') then
        begin
          VValues := DomainValuesFor(VColumn, VProp, VDomains[UpperCase(VColumn.DomainName)]);
          if (VValues = nil) or not VValues[0].Offer then
            Include(VReasons, ReasonOf(VValues));
          for VRow in VValues do
            if VRow.Offer or not pFilter.OffersOnly then
            begin
              var VNumbered: TNsRow := VRow;
              VNumbered.Id := VRows.Count + 1;
              VRows.Add(VNumbered);
            end;
        end;
      for VReason in VReasons do
        Inc(VCounts[VReason]);
    end;
    Result := VRows.ToArray;
    pRest := nil;
    for VReason := Low(TNsReason) to High(TNsReason) do
      if VCounts[VReason] > 0 then
      begin
        VOne.Reason := VReason;
        VOne.Fields := VCounts[VReason];
        pRest := pRest + [VOne];
      end;
  finally
    VRows.Free;
    VDomains.Free;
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
    begin
      VText.Append(string.Join(#9, [VRow.Choice, VRow.OldValue, VRow.Value, BoolToStr(VRow.Offer), string.Join(KEY_SEP, VRow.Tables),
        string.Join(KEY_SEP, VRow.OtherTypeTables)]));
      if VRow.Domain <> '' then
        VText.Append(Format(#9'%s'#9'%d'#9'%d'#9'%d', [VRow.Domain, VRow.Agreeing, VRow.Stated, VRow.DomainFields]));
      VText.Append(#10);
    end;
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
  Result.DomainName := Trim(TextOf(pQuery.FindField('DOMAIN_NAME')));
  Result.DisplayFormat := TextOf(pQuery.FindField(PROP_NAMES[nspDisplayFormat]));
  Result.EditFormat := TextOf(pQuery.FindField(PROP_NAMES[nspEditFormat]));
  Result.Alignment := TextOf(pQuery.FindField(PROP_NAMES[nspAlignment]));
  if Result.Alignment = ALIGN_NONE then
    Result.Alignment := '';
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

{ pKind is NS_ORIGIN_KIND or NS_ORIGIN_DOMAIN: the file is named after the command. }
function BackupOf(pRepo: TFDConnection; const pRepoPath, pKind: string): string;
begin
  Result := pRepoPath + '.before-suggest-by-' + pKind + '-' + FormatDateTime(BACKUP_STAMP, Now) + '.txt';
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
  VOrigin, VKind: string;
  VVotes: Integer;
begin
  VOld := CurrentValue(pRepo, pRow.TableName, pRow.FieldName, pRow.Prop);
  if pRow.Domain = '' then
  begin
    VKind := NS_ORIGIN_KIND;
    VOrigin := 'the same column name in ' + TableList(pRow.Tables + pRow.OtherTypeTables);
    VVotes := Length(pRow.Tables) + Length(pRow.OtherTypeTables);
  end
  else
  begin
    VKind := NS_ORIGIN_DOMAIN;
    VOrigin := 'domain ' + pRow.Domain + ': ' + TableList(pRow.Tables);
    VVotes := pRow.Agreeing;
  end;
  VOrigin := Copy(VOrigin, 1, ORIGIN_LENGTH);
  WriteValue(pRepo, pRow.TableName, pRow.FieldName, pRow.Prop, pRow.Value);
  pRepo.ExecSQL(SQL_PROVENANCE, [pRow.TableName, pRow.FieldName, pRow.PropName, pRow.Value, VKind, VOrigin,
    VVotes, pRow.ValueCount, DECIDED_OWNER, pStamp, VOld, pPlanId],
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
  Result := BackupOf(pRepo, pRepoPath, if pRows[0].Domain = '' then NS_ORIGIN_KIND else NS_ORIGIN_DOMAIN);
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
function StoredProp(const pText, pKind: string): TNsProp;
var
  VFirst, VLast: TNsProp;
begin
  VFirst := if pKind = NS_ORIGIN_DOMAIN then nspDisplayFormat else nspCaption;
  VLast := if pKind = NS_ORIGIN_DOMAIN then nspAlignment else nspWidth;
  for Result := VFirst to VLast do
    if PROP_NAMES[Result] = pText then
      Exit;
  if pKind = NS_ORIGIN_DOMAIN then
    raise ERepoError.CreateFmt('DL_FIELD_PROVENANCE: the property "%s" is no format and no alignment; nothing taken back', [pText]);
  raise ERepoError.CreateFmt('DL_FIELD_PROVENANCE: the property "%s" is neither %s nor %s; nothing taken back',
    [pText, PROP_NAMES[nspCaption], PROP_NAMES[nspWidth]]);
end;

function LastRun(pRepo: TFDConnection; const pKind: string): TArray<TStored>;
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
    OpenWide(VQuery, SQL_LAST_RUN, [pKind, pKind]);
    VTable := VQuery.FieldByName(COL_TABLE);
    VField := VQuery.FieldByName(COL_FIELD);
    VProp := VQuery.FieldByName(REPO_COL_PROPERTY);
    VValue := VQuery.FieldByName(REPO_COL_PROV_VALUE);
    VPrevious := VQuery.FieldByName(REPO_COL_PREVIOUS_VALUE);
    while not VQuery.Eof do
    begin
      VOne.TableName := VTable.AsString;
      VOne.FieldName := VField.AsString;
      VOne.Prop := StoredProp(VProp.AsString, pKind);
      VOne.Value := VValue.AsString;
      VOne.Previous := VPrevious.AsVariant;
      Result := Result + [VOne];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

function UndoNameSuggestions(pRepo: TFDConnection; const pRepoPath: string; pDryRun: Boolean; out pBackup: string;
  const pKind: string): TArray<TNsUndo>;
var
  VRun: TArray<TStored>;
  VI: Integer;
begin
  pBackup := '';
  VRun := LastRun(pRepo, pKind);
  SetLength(Result, Length(VRun));
  for VI := 0 to High(VRun) do
  begin
    Result[VI].Key := string.Join(KEY_SEP, [VRun[VI].TableName, VRun[VI].FieldName, PROP_NAMES[VRun[VI].Prop]]);
    Result[VI].Value := VRun[VI].Value;
    Result[VI].TakenBack := VarToStr(CurrentValue(pRepo, VRun[VI].TableName, VRun[VI].FieldName, VRun[VI].Prop)) = VRun[VI].Value;
  end;
  if pDryRun or (VRun = nil) then
    Exit;
  pBackup := BackupOf(pRepo, pRepoPath, pKind);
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
