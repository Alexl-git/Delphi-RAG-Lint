unit DRagLint.FieldRepo.ColumnChanges;

{ drag-lint 2.12 -- lane ORM312: what a schema refresh changes, said per column with the types as SQL writes them. The change set
  has one line per stored property (FIELD_TYPE: 16 -> 7), which does not show what happened to a column. }

interface

uses
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.ChangeSet,
  DRagLint.FieldRepo.FbSchemaRead;

/// <summary>The columns whose type, length, NOT NULL or place in the primary key a refresh changes, and the new and vanished ones.</summary>
/// <param name="pRepo">The open repository, not yet changed: it holds the old types.</param>
/// <param name="pModel">The schema of the source: it holds the new ones.</param>
/// <param name="pChanges">The changes PlanSchemaChanges found.</param>
/// <param name="pWrites">True when the run writes: the next run numbers the changes anew, so no id is named.</param>
/// <param name="pChosen">The changes the run writes; read with pWrites only.</param>
/// <returns>A heading and one line per column (`  PARTS.N_DOWN: BIGINT -> SMALLINT (smaller range)`), a table that is new or gone as one
/// line, then what to do next; nil when there is nothing to say.</returns>
/// <remarks>A vanished column names the id for --select, because its row stays in the repository until it is chosen. A property the
/// repository never held (precision or character set of an older schema version) is no change of the column.</remarks>
function ColumnChangeLines(pRepo: TFDConnection; const pModel: TFbSchemaModel; const pChanges: TArray<TFrChange>; pWrites: Boolean;
  const pChosen: TArray<TFrChange>): TArray<string>;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.Classes,
  System.Generics.Collections,
  DRagLint.FieldRepo.DbProvider,
  DRagLint.FieldRepo.DbProviderFb,
  DRagLint.FieldRepo.Alter,
  DRagLint.FieldRepo.AlterFacts,
  DRagLint.FieldRepo.SchemaFacts;

const
  TARGET_PREFIX = 'DL_FIELDS_INFO ';
  PROP_NULL_FLAG = 'NULL_FLAG';
  PROP_PRIMARY_KEY = 'PRIMARY_KEY';
  { the stored properties that make up the type; the others follow from them or are no concern of the units }
  TYPE_PROPS: array [0 .. 6] of string = ('FIELD_TYPE', 'FIELD_SUBTYPE', 'FIELD_LENGTH', 'CHAR_LENGTH', 'FIELD_SCALE', 'FIELD_PRECISION',
    'CHARSET');
  FB_CHAR = 14;
  FB_VARCHAR = 37;
  FB_FLOAT = 10;
  FB_DOUBLE = 27;
  FB_SMALLINT = 7;
  FB_INTEGER = 8;
  FB_BIGINT = 16;
  FB_INT128 = 26;
  DIGITS_SMALLINT = 4;
  DIGITS_INTEGER = 9;
  DIGITS_BIGINT = 18;
  DIGITS_INT128 = 38;

type
  { the changes of one column, collected }
  TColumnChange = record
    Table: string;
    Column: string;
    Inserted: Boolean;
    { ids of the changes that delete the row }
    Vanished: Integer;
    TypeChanged: Boolean;
    NullChanged: Boolean;
    KeyChanged: Boolean;
    { the column is part of the primary key now }
    InKey: Boolean;
  end;

  TChangeLines = class
  strict private
    FRepo: TFDConnection;
    FModel: TFbSchemaModel;
    FDialect: IFrDbDialect;
    FColumns: TList<TColumnChange>;
    FTables: TDictionary<string, TFrRepoTable>;
    FLines: TStringList;
    FGone: Boolean;
    FWrites: Boolean;
    FChosen: TArray<TFrChange>;
    procedure Collect(const pChanges: TArray<TFrChange>);
    function RepoTable(const pTable: string): TFrRepoTable;
    function InModel(const pTable: string): Boolean;
    function ModelColumn(const pItem: TColumnChange; out pColumn: TFbColumn): Boolean;
    function OldType(const pItem: TColumnChange): TFrTypeFacts;
    function TextOf(const pType: TFrTypeFacts): string;
    function Remains(pId: Integer): Boolean;
    procedure AddWholeTables;
    procedure AddColumn(const pItem: TColumnChange);
  public
    constructor Create(pRepo: TFDConnection; const pModel: TFbSchemaModel);
    destructor Destroy; override;
    function Build(const pChanges: TArray<TFrChange>; pWrites: Boolean; const pChosen: TArray<TFrChange>): TArray<string>;
  end;

function FactsOf(const pColumn: TFbColumn): TFrTypeFacts;
begin
  Result:= Default(TFrTypeFacts);
  Result.FieldType:= pColumn.FieldType;
  Result.SubType:= pColumn.SubType;
  Result.ByteLength:= pColumn.FieldLength;
  Result.CharLength:= pColumn.CharLength;
  Result.Scale:= pColumn.Scale;
  Result.Precision:= pColumn.Precision;
  Result.Charset:= pColumn.Charset;
end;

{ digits before the decimal point; 0 = no exact number }
function WholeDigits(const pType: TFrTypeFacts): Integer;
begin
  case pType.FieldType of
    FB_SMALLINT: Result:= DIGITS_SMALLINT;
    FB_INTEGER: Result:= DIGITS_INTEGER;
    FB_BIGINT: Result:= DIGITS_BIGINT;
    FB_INT128: Result:= DIGITS_INT128;
  else
    Exit(0);
  end;
  if pType.Precision > 0 then
    Result:= pType.Precision;
  Result:= Max(1, Result + pType.Scale);
end;

function IsText(const pType: TFrTypeFacts): Boolean;
begin
  Result:= pType.FieldType in [FB_CHAR, FB_VARCHAR];
end;

function LengthOf(const pType: TFrTypeFacts): Integer;
begin
  Result:= if pType.CharLength > 0 then pType.CharLength else pType.ByteLength;
end;

{ what the change means for a value the program holds; '' = every old value fits }
function Meaning(const pOld, pNew: TFrTypeFacts): string;
begin
  Result:= '';
  if IsText(pOld) and IsText(pNew) then
    Exit(if LengthOf(pNew) < LengthOf(pOld) then ' (shorter)' else '');
  if (WholeDigits(pOld) > 0) and (WholeDigits(pNew) > 0) then
  begin
    if WholeDigits(pNew) < WholeDigits(pOld) then
      Exit(' (smaller range)');
    Exit(if pNew.Scale > pOld.Scale then ' (fewer decimals)' else '');
  end;
  if (pOld.FieldType = FB_FLOAT) and (pNew.FieldType = FB_DOUBLE) then
    Exit;
  if (pOld.FieldType = FB_DOUBLE) and (pNew.FieldType = FB_FLOAT) then
    Exit(' (fewer digits)');
  if pOld.FieldType <> pNew.FieldType then
    Result:= ' (another kind)';
end;

constructor TChangeLines.Create(pRepo: TFDConnection; const pModel: TFbSchemaModel);
begin
  inherited Create;
  FRepo:= pRepo;
  FModel:= pModel;
  FDialect:= FirebirdDialect;
  FColumns:= TList<TColumnChange>.Create;
  FTables:= TDictionary<string, TFrRepoTable>.Create;
  FLines:= TStringList.Create;
end;

destructor TChangeLines.Destroy;
begin
  FLines.Free;
  FTables.Free;
  FColumns.Free;
  inherited Destroy;
end;

{ the changes come sorted by target, one block per column }
procedure TChangeLines.Collect(const pChanges: TArray<TFrChange>);
begin
  for var Change: TFrChange in pChanges do
  begin
    if not Change.Target.StartsWith(TARGET_PREFIX) then
      Continue;
    var Key: TArray<string>:= Change.Target.Substring(Length(TARGET_PREFIX)).Split(['|']);
    if Length(Key) <> 2 then
      Continue;
    var Item: TColumnChange:= Default(TColumnChange);
    var At: Integer:= FColumns.Count - 1;
    if (At >= 0) and (FColumns[At].Table = Key[0].Trim) and (FColumns[At].Column = Key[1].Trim) then
      Item:= FColumns[At]
    else
    begin
      Item.Table:= Key[0].Trim;
      Item.Column:= Key[1].Trim;
      At:= FColumns.Add(Item);
    end;
    case Change.Op of
      fcoInsert: Item.Inserted:= True;
      fcoDelete: Item.Vanished:= Change.Id;
      fcoUpdate:
        begin
          Item.TypeChanged:= Item.TypeChanged or MatchText(Change.Prop, TYPE_PROPS);
          Item.NullChanged:= Item.NullChanged or SameText(Change.Prop, PROP_NULL_FLAG);
          if SameText(Change.Prop, PROP_PRIMARY_KEY) then
          begin
            Item.KeyChanged:= True;
            Item.InKey:= Change.NewValue = '1';
          end;
        end;
    end;
    FColumns[At]:= Item;
  end;
end;

function TChangeLines.RepoTable(const pTable: string): TFrRepoTable;
begin
  if FTables.TryGetValue(pTable, Result) then
    Exit;
  { the first refresh of a new repository: no facts yet, so no table and no column was there before }
  if HasSchema(FRepo) then
    Result:= ReadRepoTable(FRepo, pTable)
  else
  begin
    Result:= Default(TFrRepoTable);
    Result.TableName:= pTable.ToUpper;
  end;
  FTables.Add(pTable, Result);
end;

function TChangeLines.InModel(const pTable: string): Boolean;
begin
  Result:= False;
  for var Column: TFbColumn in FModel.Columns do
    if Column.TableName = pTable then
      Exit(True);
end;

function TChangeLines.ModelColumn(const pItem: TColumnChange; out pColumn: TFbColumn): Boolean;
begin
  Result:= False;
  for var Column: TFbColumn in FModel.Columns do
    if (Column.TableName = pItem.Table) and (Column.ColumnName = pItem.Column) then
    begin
      pColumn:= Column;
      Exit(True);
    end;
end;

{ all zero when the repository holds no type }
function TChangeLines.OldType(const pItem: TColumnChange): TFrTypeFacts;
begin
  Result:= Default(TFrTypeFacts);
  for var Column: TFrRepoColumn in RepoTable(pItem.Table).Columns do
    if SameText(Column.Name, pItem.Column) then
      Exit(Column.DataType);
end;

function TChangeLines.TextOf(const pType: TFrTypeFacts): string;
begin
  Result:= FirebirdBinaryType(pType);
  if Result = '' then
    Result:= FDialect.TypeClause(pType, True);
  if Result = '' then
    Result:= Format('type %d', [pType.FieldType]);
end;

{ the row of a vanished column is still there after the run }
function TChangeLines.Remains(pId: Integer): Boolean;
begin
  Result:= True;
  if FWrites then
    for var Change: TFrChange in FChosen do
      if Change.Id = pId then
        Exit(False);
end;

{ one line for a table all of whose columns are new or gone; its columns leave the list }
procedure TChangeLines.AddWholeTables;
begin
  var Index: Integer:= 0;
  while Index < FColumns.Count do
  begin
    var Item: TColumnChange:= FColumns[Index];
    var IsNew: Boolean:= Item.Inserted and not RepoTable(Item.Table).Found;
    var IsGone: Boolean:= (Item.Vanished > 0) and not InModel(Item.Table);
    if not (IsNew or IsGone) then
    begin
      Inc(Index);
      Continue;
    end;
    var Count: Integer:= 0;
    for var I: Integer:= FColumns.Count - 1 downto Index do
      if FColumns[I].Table = Item.Table then
      begin
        FColumns.Delete(I);
        Inc(Count);
      end;
    FGone:= FGone or (IsGone and Remains(Item.Vanished));
    FLines.Add(Format('  %s: %s, %d column(s)', [Item.Table, if IsNew then 'new table' else 'table gone from the database', Count]));
  end;
end;

procedure TChangeLines.AddColumn(const pItem: TColumnChange);
begin
  var Name: string:= Format('  %s.%s: ', [pItem.Table, pItem.Column]);
  if pItem.Vanished > 0 then
  begin
    var Stays: Boolean:= Remains(pItem.Vanished);
    FGone:= FGone or Stays;
    FLines.Add(Format('%s%s, gone from the database; %s', [Name, TextOf(OldType(pItem)),
      if not Stays then 'its row is deleted'
      else if FWrites then 'its row stays: run refresh-schema again for the number of this change and name it with --select'
      else Format('its row stays until --select names change %d', [pItem.Vanished])]));
    Exit;
  end;
  var Column: TFbColumn;
  if not ModelColumn(pItem, Column) then
    Exit;
  var NewFacts: TFrTypeFacts:= FactsOf(Column);
  if pItem.Inserted then
  begin
    FLines.Add(Format('%snew, %s%s', [Name, TextOf(NewFacts), if Column.NullFlag <> 0 then ' NOT NULL' else '']));
    Exit;
  end;
  var Parts: TArray<string>:= nil;
  if pItem.TypeChanged then
  begin
    var Old: TFrTypeFacts:= OldType(pItem);
    { what the repository did not hold before is no change: the row reader gives no character set, an older schema no precision }
    if not SameText(NewFacts.Charset, 'OCTETS') then
      NewFacts.Charset:= '';
    if (Old.Precision = 0) and (Old.FieldType = NewFacts.FieldType) and (Old.Scale = NewFacts.Scale) then
      Old.Precision:= NewFacts.Precision;
    if TextOf(Old) <> TextOf(NewFacts) then
      Parts:= [Format('%s -> %s%s', [TextOf(Old), TextOf(NewFacts), Meaning(Old, NewFacts)])];
  end;
  if pItem.NullChanged then
    Parts:= Parts + [if Column.NullFlag <> 0 then 'NOT NULL now' else 'takes NULL now'];
  if pItem.KeyChanged then
    Parts:= Parts + [if pItem.InKey then 'part of the primary key now' else 'no part of the primary key now'];
  if Parts <> nil then
    FLines.Add(Name + string.Join(', ', Parts));
end;

function TChangeLines.Build(const pChanges: TArray<TFrChange>; pWrites: Boolean; const pChosen: TArray<TFrChange>): TArray<string>;
begin
  FWrites:= pWrites;
  FChosen:= pChosen;
  Collect(pChanges);
  AddWholeTables;
  for var Item: TColumnChange in FColumns do
    AddColumn(Item);
  if FLines.Count = 0 then
    Exit(nil);
  FLines.Insert(0, 'columns that changed since the last refresh:');
  if FGone then
    FLines.Add('  generated units still read and write a column whose row stays: every Load and Save of its table fails until the row is gone ' +
      'and update-orm has run');
  FLines.Add('  next: repo update-orm writes the units of these tables; build client and server together afterwards');
  Result:= FLines.ToStringArray;
end;

function ColumnChangeLines(pRepo: TFDConnection; const pModel: TFbSchemaModel; const pChanges: TArray<TFrChange>; pWrites: Boolean;
  const pChosen: TArray<TFrChange>): TArray<string>;
begin
  var Lines: TChangeLines:= TChangeLines.Create(pRepo, pModel);
  try
    Result:= Lines.Build(pChanges, pWrites, pChosen);
  finally
    Lines.Free;
  end;
end;

end.