unit DRagLint.Report.ChangePreview.Repo;

{ drag-lint 2.15 -- lane PREVIEW315: the change against the field repository and, when a connection is given, against the live
  database. The repository says what the field is today and which keys, checks, lookups, grid columns and stored events use it. The
  database says what else depends on it, what Firebird would do with the change (DRagLint.FieldRepo.Alter, planned from the live
  table with this one change, so nothing else that differs gets in), and which rows are in the way. Nothing is written. }

interface

uses
  System.SysUtils, FireDAC.Comp.Client, DRagLint.FieldRepo.Alter, DRagLint.FieldRepo.BreakingRows, DRagLint.Report.ChangePreview;

type
  /// <summary>The change cannot be looked at: no such field, a value that is none, or nothing changes.</summary>
  EPreviewRefused = class(Exception);

  /// <summary>What the repository holds of the table, as the database part needs it.</summary>
  TPreviewRepo = record
    /// <summary>The table before the change.</summary>
    Table: TFrRepoTable;
    /// <summary>The column after the change.</summary>
    NewColumn: TFrRepoColumn;
    /// <summary>The new CHECK for fcCheck; nil for every other change.</summary>
    NewChecks: TArray<TFrTableCheck>;
    /// <summary>The places the repository knows, not judged.</summary>
    Places: TArray<TPreviewPlace>;
  end;

/// <summary>Reads a change as the command line writes it.</summary>
/// <param name="pField">TABLE.FIELD, any case.</param>
/// <param name="pText">`kind=value`: caption, width, format, type, not-null (yes / no), check (empty = the CHECK goes), rename.</param>
/// <returns>The change without its old value.</returns>
/// <exception cref="EPreviewRefused">One of the two is not of that form.</exception>
function ParseFieldChange(const pField, pText: string): TFieldChange;

/// <summary>Reads the field and its places from the repository, and completes the change.</summary>
/// <param name="pRepo">An open repository, read only.</param>
/// <param name="pChange">Receives OldValue, TypeStep, NewDelphiType and HasDefault.</param>
/// <returns>The table and the places.</returns>
/// <exception cref="EPreviewRefused">The repository has no such field, the value does not fit in, or it is the value of today.</exception>
function ReadRepoPlaces(pRepo: TFDConnection; var pChange: TFieldChange): TPreviewRepo;

/// <summary>Asks the live database about the change.</summary>
/// <param name="pConnection">Connection string; every read runs in a read-only transaction.</param>
/// <param name="pRepo">ReadRepoPlaces of the change.</param>
/// <param name="pChange">The change.</param>
/// <param name="pMaxRows">Rows to name per rule; 0 = only their number.</param>
/// <param name="pDatabase">Receives the name of the database.</param>
/// <param name="pLimits">Receives what could not be answered.</param>
/// <returns>The objects that depend on the field, what Firebird does with the change, the rows in the way; not judged.</returns>
/// <exception cref="EPreviewRefused">The database has no such table or field.</exception>
function ReadDatabasePlaces(const pConnection: string; const pRepo: TPreviewRepo; const pChange: TFieldChange; pMaxRows: Integer;
  out pDatabase: string; out pLimits: TArray<string>): TArray<TPreviewPlace>;

implementation

uses
  System.StrUtils, System.RegularExpressions, Data.DB, DRagLint.Sql.WideBind, DRagLint.FieldRepo.AlterFacts, DRagLint.FieldRepo.DbProvider,
  DRagLint.FieldRepo.DbProviderFb, DRagLint.FieldRepo.EventSide, DRagLint.FieldRepo.FbDdl, DRagLint.FieldRepo.FbSchemaRead,
  DRagLint.FieldRepo.FbTypes, DRagLint.FieldRepo.Schema;

type
  TRepoReader = class
  strict private
    FRepo: TFDConnection;
    FChange: TFieldChange;
    FResult: TPreviewRepo;
    FVersion: Integer;
    FIsLook: Boolean;
    function RowsOf(const pSql: string): TArray<TArray<string>>;
    procedure Add(pGroup: TPreviewGroup; pRole: TPreviewRole; const pName, pDetail: string);
    function FindField(out pColumn: TFrRepoColumn): Boolean;
    procedure CompleteLook;
    procedure CompleteType(const pColumn: TFrRepoColumn);
    procedure CompleteCheck(const pColumn: TFrRepoColumn);
    procedure CompleteRename;
    procedure Complete;
    procedure AddKeys;
    procedure AddIndexes;
    procedure AddUses;
    procedure AddGridColumns;
    procedure AddLookups;
    procedure AddEvents;
  public
    constructor Create(pRepo: TFDConnection; const pChange: TFieldChange);
    function Read(out pChange: TFieldChange): TPreviewRepo;
  end;

const
  LF = #10;
  LOOK_COLUMNS: array[fcCaption..fcFormat] of string = ('DISPLAY_LABEL', 'DISPLAY_WIDTH', 'DISPLAY_FORMAT');
  MAX_CAPTION = 40;
  MAX_FORMAT = 20;
  MAX_NAME = 63;
  YES_NO: array[Boolean] of string = ('no', 'yes');
  KIND_CHECK = 'CHECK';
  KIND_INDEX = 'INDEX';
  CHANGE_FORM = '--change takes kind=value: caption=<text>, width=<number>, format=<text>, type=<SQL type>, not-null=yes|no, check=<condition> (empty = the CHECK goes), rename=<new name>';

{ The word pName stands in pText. }
function HasWord(const pText, pName: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, '(?<![\w$])' + TRegEx.Escape(pName) + '(?![\w$])', [roIgnoreCase]);
end;

function ParseFieldChange(const pField, pText: string): TFieldChange;
begin
  Result:= Default(TFieldChange);
  var Names: TArray<string>:= pField.Trim.ToUpper.Split(['.']);
  if (Length(Names) <> 2) or (Names[0].Trim = '') or (Names[1].Trim = '') then
    raise EPreviewRefused.Create('--field takes TABLE.FIELD');
  Result.Table:= Names[0].Trim;
  Result.Field:= Names[1].Trim;
  var Mark: Integer:= Pos('=', pText);
  var Word: string:= LowerCase(Trim(Copy(pText, 1, Mark - 1)));
  if (Mark = 0) or not MatchStr(Word, CHANGE_WORDS) then raise EPreviewRefused.Create(CHANGE_FORM);
  Result.Kind:= TFieldChangeKind(IndexStr(Word, CHANGE_WORDS));
  Result.NewValue:= Trim(Copy(pText, Mark + 1, MaxInt));
  if Result.Kind = fcNotNull then
  begin
    Result.NewValue:= LowerCase(Result.NewValue);
    if not MatchStr(Result.NewValue, YES_NO) then raise EPreviewRefused.Create('--change not-null takes yes or no');
    if Result.NewValue = YES_NO[False] then Result.Kind:= fcNullable;
  end
  else if Result.Kind = fcCheck then
  begin
    if Result.NewValue = '' then Result.Kind:= fcNoCheck;
  end
  else if (Result.NewValue = '') and not (Result.Kind in [fcCaption, fcFormat]) then
    raise EPreviewRefused.CreateFmt('--change %s needs a value', [Word]);
end;

{ ---- the repository ---- }

constructor TRepoReader.Create(pRepo: TFDConnection; const pChange: TFieldChange);
begin
  inherited Create;
  FRepo:= pRepo;
  FChange:= pChange;
  FVersion:= RepoSchemaVersion(pRepo);
  FIsLook:= pChange.IsLook;
end;

{ Every row of a query with the parameters :T (table) and :F (field), as text; NULL is ''. }
function TRepoReader.RowsOf(const pSql: string): TArray<TArray<string>>;
begin
  Result:= nil;
  var Query: TFDQuery:= TFDQuery.Create(nil);
  try
    Query.Connection:= FRepo;
    OpenWide(Query, pSql, [FChange.Table, FChange.Field]);
    while not Query.Eof do
    begin
      var Row: TArray<string>:= nil;
      for var I: Integer:= 0 to Query.FieldCount - 1 do Row:= Row + [Query.Fields[I].AsString];
      Result:= Result + [Row];
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

procedure TRepoReader.Add(pGroup: TPreviewGroup; pRole: TPreviewRole; const pName, pDetail: string);
begin
  FResult.Places:= FResult.Places + [TPreviewPlace.Make(pGroup, pRole, pName, pDetail)];
end;

{ False = a calculated or lookup field, which the database does not have. }
function TRepoReader.FindField(out pColumn: TFrRepoColumn): Boolean;
begin
  for var Column: TFrRepoColumn in FResult.Table.Columns do
    if SameText(Column.Name, FChange.Field) then
    begin
      pColumn:= Column;
      Exit(True);
    end;
  pColumn:= Default(TFrRepoColumn);
  if not MatchText(FChange.Field, FResult.Table.OtherRows) then
    raise EPreviewRefused.CreateFmt(if FResult.Table.Found or (FResult.Table.OtherRows <> nil) then 'the repository has no field %s.%s' else 'the repository has no table %s',
      [FChange.Table, FChange.Field]);
  Result:= False;
end;

procedure TRepoReader.CompleteLook;
begin
  var Rows: TArray<TArray<string>>:= RowsOf('SELECT "' + LOOK_COLUMNS[FChange.Kind] + '" FROM "DL_FIELDS_INFO" WHERE UPPER(TRIM("TABLE_NAME")) = :T AND UPPER(TRIM("FIELD_NAME")) = :F');
  FChange.OldValue:= if Rows = nil then '' else Rows[0][0].Trim;
  if FChange.Kind = fcWidth then
  begin
    if FChange.OldValue = '0' then FChange.OldValue:= '';
    if StrToIntDef(FChange.NewValue, 0) <= 0 then raise EPreviewRefused.Create('--change width takes a number of characters above 0');
    FChange.NewValue:= StrToInt(FChange.NewValue).ToString;
  end;
  var Max: Integer:= if FChange.Kind = fcCaption then MAX_CAPTION else MAX_FORMAT;
  if Length(FChange.NewValue) > Max then
    raise EPreviewRefused.CreateFmt('the repository keeps %d characters of a %s; this one has %d', [Max, CHANGE_WORDS[FChange.Kind], Length(FChange.NewValue)]);
end;

{ The type the text stands for: a domain of the repository, or a type as CREATE TABLE takes it. }
procedure TRepoReader.CompleteType(const pColumn: TFrRepoColumn);
var
  Model: TFbSchemaModel;
  OldVar, NewVar: string;
begin
  FResult.NewColumn.DomainName:= '';
  for var Domain: TFrDomainFacts in FResult.Table.Domains do
    if SameText(Domain.Name, FChange.NewValue) then
    begin
      FResult.NewColumn.DomainName:= Domain.Name;
      FResult.NewColumn.DataType:= Domain.DataType;
      FResult.NewColumn.NotNull:= pColumn.NotNull or Domain.NotNull;
    end;
  if FResult.NewColumn.DomainName = '' then
  begin
    try
      Model:= ReadDdlText('CREATE TABLE T (C ' + FChange.NewValue + ');', '--change type').Model;
    except
      on E: EFbDdlError do raise EPreviewRefused.Create('--change type: ' + E.Message);
    end;
    if (Length(Model.Columns) <> 1) or (Model.Constraints <> nil) or (Model.Columns[0].DomainName <> '') or (Model.Columns[0].FieldType = 0) then
      raise EPreviewRefused.CreateFmt('--change type: %s is no type and no domain of the repository', [FChange.NewValue]);
    if (Model.Columns[0].NullFlag <> 0) or (Model.Columns[0].DefaultSource <> '') then
      raise EPreviewRefused.Create('--change type takes the type alone; NOT NULL is a change of its own');
    var Column: TFbColumn:= Model.Columns[0];
    var NewType: TFrTypeFacts:= Default(TFrTypeFacts);
    NewType.FieldType:= Column.FieldType;
    NewType.SubType:= Column.SubType;
    NewType.ByteLength:= Column.FieldLength;
    NewType.CharLength:= Column.CharLength;
    NewType.Scale:= Column.Scale;
    NewType.Precision:= Column.Precision;
    NewType.Charset:= Column.Charset;
    FResult.NewColumn.DataType:= NewType;
  end;
  var Dialect: IFrDbDialect:= FirebirdDialect;
  FChange.OldValue:= Dialect.TypeClause(pColumn.DataType, False);
  var NewText: string:= Dialect.TypeClause(FResult.NewColumn.DataType, False);
  FChange.NewValue:= if FResult.NewColumn.DomainName = '' then NewText else FResult.NewColumn.DomainName + ' (' + NewText + ')';
  case CompareTypes(pColumn.DataType, FResult.NewColumn.DataType) of
    ftsSame: FChange.TypeStep:= tsSame;
    ftsWider: FChange.TypeStep:= tsWider;
    ftsNarrower: FChange.TypeStep:= tsNarrower;
    ftsOther: FChange.TypeStep:= tsOther;
  end;
  if (FChange.TypeStep = tsSame) and SameText(pColumn.DomainName, FResult.NewColumn.DomainName) then
    raise EPreviewRefused.CreateFmt('nothing changes: the type of %s.%s is %s', [FChange.Table, FChange.Field, FChange.OldValue]);
  var OldFacts: TFrTypeFacts:= pColumn.DataType;
  var NewFacts: TFrTypeFacts:= FResult.NewColumn.DataType;
  FChange.NewDelphiType:= TryFbFieldVarType(OldFacts.FieldType, OldFacts.SubType, OldFacts.ByteLength, OldVar) and
    TryFbFieldVarType(NewFacts.FieldType, NewFacts.SubType, NewFacts.ByteLength, NewVar) and not SameText(OldVar, NewVar);
end;

procedure TRepoReader.CompleteCheck(const pColumn: TFrRepoColumn);
begin
  var Known: TArray<string>:= nil;
  for var Check: TFrTableCheck in ReadRepoChecks(FRepo, FChange.Table) do
    if HasWord(Check.Source, FChange.Field) then Known:= Known + [Check.Name + ' ' + Check.Source];
  for var Domain: TFrDomainFacts in FResult.Table.Domains do
    if SameText(Domain.Name, pColumn.DomainName) and (Domain.CheckSource <> '') then
      Known:= Known + ['domain ' + Domain.Name + ' ' + Domain.CheckSource];
  FChange.OldValue:= string.Join('; ', Known);
  if FChange.Kind = fcNoCheck then
  begin
    if Known = nil then raise EPreviewRefused.CreateFmt('nothing changes: the repository has no CHECK on %s.%s', [FChange.Table, FChange.Field]);
    Exit;
  end;
  var Condition: string:= CheckCondition(FChange.NewValue, FChange.Field);
  if Condition = '' then Condition:= CheckCondition(KIND_CHECK + ' (' + FChange.NewValue + ')', FChange.Field);
  if (Condition = '') or not HasWord(Condition, FChange.Field) then
    raise EPreviewRefused.CreateFmt('--change check takes a condition that names %s or VALUE', [FChange.Field]);
  FChange.NewValue:= Condition;
  var Check: TFrTableCheck:= Default(TFrTableCheck);
  Check.Name:= '(new)';
  Check.Source:= KIND_CHECK + ' (' + Condition + ')';
  FResult.NewChecks:= [Check];
end;

procedure TRepoReader.CompleteRename;
begin
  FChange.OldValue:= FChange.Field;
  FChange.NewValue:= FChange.NewValue.ToUpper;
  if not TRegEx.IsMatch(FChange.NewValue, '^[A-Z][A-Z0-9_$]*$') or (Length(FChange.NewValue) > MAX_NAME) then
    raise EPreviewRefused.CreateFmt('--change rename: %s is no name of a field (letters, digits, _ and $, at most %d)', [FChange.NewValue, MAX_NAME]);
  if FChange.NewValue = FChange.Field then raise EPreviewRefused.Create('nothing changes: the field has this name');
  var Names: TArray<string>:= FResult.Table.OtherRows;
  for var Column: TFrRepoColumn in FResult.Table.Columns do Names:= Names + [Column.Name];
  if MatchText(FChange.NewValue, Names) then raise EPreviewRefused.CreateFmt('%s has a field %s already', [FChange.Table, FChange.NewValue]);
  FResult.NewColumn.Name:= FChange.NewValue;
end;

procedure TRepoReader.Complete;
var
  Column: TFrRepoColumn;
begin
  if not FindField(Column) and not FIsLook then
    raise EPreviewRefused.CreateFmt('%s.%s is a calculated or lookup field: only its caption, width and format can be looked at', [FChange.Table, FChange.Field]);
  FResult.NewColumn:= Column;
  FChange.HasDefault:= (Column.DefaultValue <> '') and not SameText(Column.DefaultValue, 'NULL');
  var DomainNotNull: Boolean:= False;
  for var Domain: TFrDomainFacts in FResult.Table.Domains do
    if (Column.DomainName <> '') and SameText(Domain.Name, Column.DomainName) then
    begin
      FChange.HasDefault:= FChange.HasDefault or (Domain.DefaultSource <> '');
      DomainNotNull:= Domain.NotNull;
    end;
  case FChange.Kind of
    fcType: CompleteType(Column);
    fcRename: CompleteRename;
    fcCheck, fcNoCheck: CompleteCheck(Column);
    fcNotNull, fcNullable:
      begin
        FChange.OldValue:= YES_NO[Column.NotNull or DomainNotNull];
        FResult.NewColumn.NotNull:= FChange.Kind = fcNotNull;
      end;
  else
    CompleteLook;
  end;
  if (FChange.Kind <> fcCheck) and SameStr(FChange.OldValue, FChange.NewValue) then
    raise EPreviewRefused.CreateFmt('nothing changes: the %s of %s.%s is %s', [CHANGE_WORDS[FChange.Kind], FChange.Table, FChange.Field,
      if FChange.OldValue = '' then '(none)' else FChange.OldValue]);
end;

{ The keys the field is in, and the foreign keys of other tables that point at it. }
procedure TRepoReader.AddKeys;
const
  SQL_KEYS = 'SELECT C."CONSTRAINT_NAME", C."KIND", COALESCE(C."REF_TABLE", '''') FROM "DL_CONSTRAINTS" C JOIN "DL_CONSTRAINT_COLUMNS" S ON S."CONSTRAINT_NAME" = C."CONSTRAINT_NAME"' +
    ' WHERE UPPER(TRIM(C."TABLE_NAME")) = :T AND UPPER(TRIM(S."COLUMN_NAME")) = :F AND C."KIND" <> ''CHECK'' ORDER BY 1';
  SQL_CHILDREN = 'SELECT C."CONSTRAINT_NAME", C."TABLE_NAME" FROM "DL_CONSTRAINTS" C JOIN "DL_CONSTRAINT_COLUMNS" S ON S."CONSTRAINT_NAME" = C."REF_CONSTRAINT"' +
    ' WHERE UPPER(TRIM(C."REF_TABLE")) = :T AND UPPER(TRIM(S."COLUMN_NAME")) = :F ORDER BY 1';
begin
  for var Row: TArray<string> in RowsOf(SQL_KEYS) do
    Add(pgDatabase, prDbKey, Row[0], Row[1] + (if Row[2] = '' then '' else ' to ' + Row[2]) + ', as the repository has it');
  for var Row: TArray<string> in RowsOf(SQL_CHILDREN) do
    Add(pgDatabase, prDbKey, Row[0], 'FK of table ' + Row[1] + ' points at it, as the repository has it');
end;

procedure TRepoReader.AddIndexes;
const
  SQL_INDEXES = 'SELECT I."INDEX_NAME" FROM "DL_INDICES" I JOIN "DL_INDEX_SEGMENTS" S ON S."INDEX_NAME" = I."INDEX_NAME"' +
    ' WHERE UPPER(TRIM(I."TABLE_NAME")) = :T AND UPPER(TRIM(S."COLUMN_NAME")) = :F ORDER BY 1';
  SQL_EXPRESSIONS = 'SELECT "INDEX_NAME", "EXPRESSION_SOURCE" FROM "DL_INDICES" WHERE UPPER(TRIM("TABLE_NAME")) = :T AND COALESCE("EXPRESSION_SOURCE", '''') <> '''' AND :F <> '''' ORDER BY 1';
begin
  for var Row: TArray<string> in RowsOf(SQL_INDEXES) do Add(pgDatabase, prDbIndex, Row[0], 'index, as the repository has it');
  for var Row: TArray<string> in RowsOf(SQL_EXPRESSIONS) do
    if HasWord(Row[1], FChange.Field) then Add(pgDatabase, prDbUse, Row[0], 'expression index ' + Row[1] + ', as the repository has it');
end;

{ CHECKs and computed columns that name the field. }
procedure TRepoReader.AddUses;
const
  SQL_COMPUTED = 'SELECT "FIELD_NAME", "COMPUTED_SOURCE" FROM "DL_FIELDS_INFO" WHERE UPPER(TRIM("TABLE_NAME")) = :T AND COALESCE("COMPUTED_SOURCE", '''') <> '''' AND UPPER(TRIM("FIELD_NAME")) <> :F ORDER BY 1';
begin
  for var Check: TFrTableCheck in ReadRepoChecks(FRepo, FChange.Table) do
    if HasWord(Check.Source, FChange.Field) then Add(pgDatabase, prDbUse, Check.Name, Check.Source + ', as the repository has it');
  for var Row: TArray<string> in RowsOf(SQL_COMPUTED) do
    if HasWord(Row[1], FChange.Field) then Add(pgDatabase, prDbUse, FChange.Table + '.' + Row[0], 'computed column ' + Row[1] + ', as the repository has it');
end;

{ Only a new name, a caption and a width can be seen in the stored grid columns. }
procedure TRepoReader.AddGridColumns;
begin
  if not (FChange.Kind in [fcCaption, fcWidth, fcRename]) or (FVersion < REPO_SCHEMA_VERSION_GRID) then Exit;
  for var Row: TArray<string> in RowsOf('SELECT "FORM_NAME", "VIEW_NAME", "COLUMN_NAME", "' + REPO_COL_CAPTION + '", "' + REPO_COL_WIDTH + '" FROM "DL_GRID_COLUMNS"' +
    ' WHERE UPPER(TRIM("TABLE_NAME")) = :T AND UPPER(TRIM("FIELD_NAME")) = :F ORDER BY 1, 2, 3') do
  begin
    var Place: TPreviewPlace:= TPreviewPlace.Make(pgRepository, if FIsLook then prRepoLook else prRepoName, string.Join('.', [Row[0], Row[1], Row[2]]), 'grid column in the repository');
    Place.OwnValue:= if FChange.Kind = fcCaption then Row[3] else Row[4];
    Place.HasOwn:= Place.OwnValue <> '';
    FResult.Places:= FResult.Places + [Place];
  end;
end;

procedure TRepoReader.AddLookups;
begin
  for var Row: TArray<string> in RowsOf('SELECT "TABLE_NAME", "FIELD_NAME", "SOURCEKEY", "DESTTABLE", "DESTKEY", "DESTVALUE" FROM "DL_FIELDS_INFO" WHERE "ISLOOKUP" <> 0 AND' +
    ' ((UPPER(TRIM("DESTTABLE")) = :T AND (UPPER(TRIM("DESTKEY")) = :F OR UPPER(TRIM("DESTVALUE")) = :F)) OR (UPPER(TRIM("TABLE_NAME")) = :T AND UPPER(TRIM("SOURCEKEY")) = :F)) ORDER BY 1, 2') do
    Add(pgLookup, prLookup, Row[0] + '.' + Row[1], Format('lookup field in the repository: %s to %s.%s, shows %s', [Row[2], Row[3], Row[4], Row[5]]));
end;

{ Code the repository keeps for this table and that belongs to the field or names it. }
procedure TRepoReader.AddEvents;
var
  Bodies: TArray<string>;
begin
  var Events: TArray<TFrEventSide>:= LoadEventCode(FRepo, FChange.Table, Bodies);
  for var I: Integer:= 0 to High(Events) do
  begin
    var Own: Boolean:= SameText(Events[I].Item, FChange.Field);
    if not Own and not HasWord(Bodies[I], FChange.Field) then Continue;
    Add(pgEvent, if Own and MatchText(Events[I].Event, ['OnGetText', 'OnGetDisplayText']) then prTextEvent else prEvent, Events[I].Path,
      Events[I].Event + ', code in the repository');
  end;
end;

function TRepoReader.Read(out pChange: TFieldChange): TPreviewRepo;
begin
  FResult:= Default(TPreviewRepo);
  FResult.Table:= ReadRepoTable(FRepo, FChange.Table);
  Complete;
  AddKeys;
  if FVersion >= REPO_SCHEMA_VERSION_REGEN then
  begin
    AddIndexes;
    AddUses;
  end;
  AddGridColumns;
  AddLookups;
  AddEvents;
  pChange:= FChange;
  Result:= FResult;
end;

function ReadRepoPlaces(pRepo: TFDConnection; var pChange: TFieldChange): TPreviewRepo;
begin
  var Reader: TRepoReader:= TRepoReader.Create(pRepo, pChange);
  try
    Result:= Reader.Read(pChange);
  finally
    Reader.Free;
  end;
end;

{ ---- the database ---- }

{ The live table as a repository would describe it, with this one change. }
function WantedTable(const pRepo: TPreviewRepo; const pLive: TFrTableFacts; const pChange: TFieldChange): TFrRepoTable;
begin
  Result:= Default(TFrRepoTable);
  Result.TableName:= pLive.TableName;
  Result.Found:= True;
  Result.Domains:= pLive.Domains;
  for var Live: TFrColumnFacts in pLive.Columns do
  begin
    var Column: TFrRepoColumn:= Default(TFrRepoColumn);
    Column.Name:= Live.Name;
    Column.DomainName:= Live.DomainName;
    Column.DataType:= Live.DataType;
    Column.NotNull:= Live.NotNull;
    if SameText(Live.Name, pChange.Field) then
    begin
      Column.Name:= pRepo.NewColumn.Name;
      if pChange.Kind = fcType then
      begin
        Column.DomainName:= pRepo.NewColumn.DomainName;
        Column.DataType:= pRepo.NewColumn.DataType;
        if Column.DataType.Charset = '' then Column.DataType.Charset:= Live.DataType.Charset;
        for var Domain: TFrDomainFacts in pRepo.Table.Domains do
          if SameText(Domain.Name, Column.DomainName) then Result.Domains:= Result.Domains + [Domain];
      end;
      if pChange.Kind in [fcNotNull, fcNullable] then Column.NotNull:= pRepo.NewColumn.NotNull;
    end;
    Result.Columns:= Result.Columns + [Column];
  end;
end;

function RowText(const pRule: TFrBreakingRule; const pRow: TFrBreakingRow): string;
begin
  Result:= '';
  for var I: Integer:= 0 to High(pRow.Key) do Result:= Result + (if I = 0 then '' else ', ') + pRule.KeyColumns[I] + '=' + pRow.Key[I].Text;  // dl:ok concat-in-loop@0000 -- REVIEWED 2026-12-30 PREVIEW315: the columns of one key
end;

function RulePlace(const pRule: TFrBreakingRule): TPreviewPlace;
begin
  if pRule.Count = BREAKING_NOT_TESTED then Exit(TPreviewPlace.Make(pgRows, prRowsNotTested, pRule.Title, pRule.Problem));
  if pRule.Count = 0 then Exit(TPreviewPlace.Make(pgRows, prRowsNone, pRule.Title, '0 rows'));
  var Keys: TArray<string>:= nil;
  for var Row: TFrBreakingRow in pRule.Rows do Keys:= Keys + [RowText(pRule, Row)];
  Result:= TPreviewPlace.Make(pgRows, prRowsBreak, pRule.Title, Format('%d row(s)%s; all of them: %s', [pRule.Count,
    if Keys = nil then '' else ': ' + string.Join('; ', Keys), pRule.SelectAll]));
end;

{ One count over the table; a question the database does not take is "not tested", never "no rows". }
function CountPlace(const pProvider: IFrDbProvider; const pTitle, pSql: string): TPreviewPlace;
begin
  try
    if pSql = '' then Exit(TPreviewPlace.Make(pgRows, prRowsNotTested, pTitle, 'there is no question for these types'));
    var Count: Int64:= pProvider.ReadScalar(pSql);
    Result:= TPreviewPlace.Make(pgRows, if Count > 0 then prRowsBreak else prRowsNone, pTitle, Format('%d row(s)', [Count]));
  except
    on E: Exception do Result:= TPreviewPlace.Make(pgRows, prRowsNotTested, pTitle, E.Message);
  end;
end;

function DependencyPlaces(const pLive: TFrTableFacts; const pField: string): TArray<TPreviewPlace>;
begin
  Result:= nil;
  var Known: TArray<string>:= nil;
  for var Item: TFrDependency in pLive.Dependencies do
  begin
    if not SameText(Item.ColumnName, pField) or MatchStr(Item.KindText + ' ' + Item.DependentName, Known) then Continue;
    Known:= Known + [Item.KindText + ' ' + Item.DependentName];
    Result:= Result + [TPreviewPlace.Make(pgDatabase, prDbUse, Item.DependentName, Item.KindText + ' of the database')];
  end;
  for var Key: TFrKeyFacts in pLive.Keys do
    if MatchText(pField, Key.Columns) then
      Result:= Result + [TPreviewPlace.Make(pgDatabase, if Key.Kind = KIND_INDEX then prDbIndex else prDbKey, Key.Name, Key.Kind + ' of the database')];
end;

function PlanPlaces(const pPlan: TFrAlterPlan): TArray<TPreviewPlace>;
begin
  Result:= nil;
  for var Item: TFrAlterChange in pPlan.Changes do
    Result:= Result + [if Item.Change.Blocked <> '' then TPreviewPlace.Make(pgDatabase, prDbRefusal, 'ALTER TABLE ' + pPlan.TableName, Item.Change.Blocked)
      else TPreviewPlace.Make(pgDatabase, prDbPlan, 'ALTER TABLE ' + pPlan.TableName, string.Join('; ', Item.Ddl))];
end;

function ReadDatabasePlaces(const pConnection: string; const pRepo: TPreviewRepo; const pChange: TFieldChange; pMaxRows: Integer;
  out pDatabase: string; out pLimits: TArray<string>): TArray<TPreviewPlace>;
var
  Column: TFrColumnFacts;
  Reader: IFrRowReader;
  Plan: TFrAlterPlan;
  Options: TFrAlterOptions;
begin
  pLimits:= nil;
  var Provider: IFrDbProvider:= OpenFirebirdProvider(pConnection);
  pDatabase:= Provider.DatabaseName;
  var Live: TFrTableFacts:= Provider.ReadTable(pChange.Table);
  if not Live.Exists then raise EPreviewRefused.CreateFmt('the database has no table %s', [pChange.Table]);
  if not Live.FindColumn(pChange.Field, Column) then raise EPreviewRefused.CreateFmt('the database has no field %s.%s', [pChange.Table, pChange.Field]);
  Result:= DependencyPlaces(Live, pChange.Field);
  if pChange.IsLook then Exit;
  var Wanted: TFrRepoTable:= WantedTable(pRepo, Live, pChange);
  Options:= Default(TFrAlterOptions);
  if pChange.Kind = fcRename then
  begin
    var Rename: TFrRename:= Default(TFrRename);
    Rename.OldName:= Column.Name;
    Rename.NewName:= pChange.NewValue;
    Options.Renames:= [Rename];
  end;
  Plan:= Default(TFrAlterPlan);
  try
    Plan:= PlanAlter(Wanted, Live, Options, Provider.Dialect);
  except
    on E: EFrAlterError do Result:= Result + [TPreviewPlace.Make(pgDatabase, prDbRefusal, 'ALTER TABLE ' + pChange.Table, E.Message)];
  end;
  Result:= Result + PlanPlaces(Plan);
  if (Plan.TableName <> '') and (Plan.Changes = nil) and not (pChange.Kind in [fcCheck, fcNoCheck]) then
    pLimits:= pLimits + ['The database is in the wanted state already: ' + pChange.Shown];
  if (pChange.Kind = fcType) and (pChange.TypeStep in [tsNarrower, tsOther]) then
    Exit(Result + [CountPlace(Provider, 'values that do not convert', Provider.Dialect.CountCastFailures(pChange.Table, Column.Name, pRepo.NewColumn.DataType)),
      CountPlace(Provider, 'values that lose a part', Provider.Dialect.CountLosses(pChange.Table, Column.Name, Column.DataType, pRepo.NewColumn.DataType))]);
  if not (pChange.Kind in [fcNotNull, fcCheck, fcType]) or not Supports(Provider, IFrRowReader, Reader) then Exit;
  for var Rule: TFrBreakingRule in FindBreakingRows(Reader, Provider.Dialect, Wanted, pRepo.NewChecks, Live, Plan, pMaxRows) do
    Result:= Result + [RulePlace(Rule)];
end;

end.
