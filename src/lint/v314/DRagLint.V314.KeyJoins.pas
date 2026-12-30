unit DRagLint.V314.KeyJoins;

{ drag-lint 2.14, repository rule schema-join-not-on-key: two tables that a foreign key links are joined on other columns, or on a
  part of a key of several columns. }

interface

uses
  DRagLint.FieldRepo.SchemaKeys
  , DRagLint.V210.SqlScript
  , DRagLint.V314.SqlSearch
  ;

const
  /// <summary>A join that is not on the foreign key.</summary>
  RULE_JOIN_KEY = 'schema-join-not-on-key';

/// <summary>The joins of one query that do not follow the foreign key between their tables.</summary>
/// <param name="AQuery">The query.</param>
/// <param name="AKeys">The keys of the field repository.</param>
/// <returns>At most one hit per pair of tables, on the first column of the join; nil when none.</returns>
/// <remarks>Silent when no foreign key links the tables, when the join covers one of them or a unique key of either table, when a missing
/// column is compared with a value, when both columns point to the same key of a third table, and when the query is not certain.</remarks>
function FindJoinsOffKey(const AQuery: TSqlQuery; const AKeys: ISchemaKeys): TArray<TSqlHit>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  ;

const
  MSG_OTHER = '%s and %s are joined on %s, but the foreign key %s links them by %s (field repository): rows that do not belong together can match';
  MSG_PART = '%s and %s are joined on a part of the foreign key %s, %s is missing (field repository): one row matches several';

type
  { Which columns of a query have the same value. }
  TEqualColumns = class
  strict private
    FParent: TDictionary<string, string>;
    function RootOf(const AItem: string): string;
    procedure Join(const AItem, AOther: string);
  public
    constructor Create(const AQuery: TSqlQuery);
    destructor Destroy; override;
    { A.X and B.Y have the same value }
    function Same(ATable: Integer; const AColumn: string; AOther: Integer; const AOtherColumn: string): Boolean;
  end;

function ItemOf(ATable: Integer; const AColumn: string): string;
begin
  Result:= ATable.ToString + '.' + AColumn;
end;

constructor TEqualColumns.Create(const AQuery: TSqlQuery);
begin
  inherited Create;
  FParent:= TDictionary<string, string>.Create;
  for var LJoin: TSqlJoin in AQuery.Joins do Join(ItemOf(LJoin.Left.Table, LJoin.Left.Column), ItemOf(LJoin.Right.Table, LJoin.Right.Column));
  for var LBound: TSqlBound in AQuery.Bounds do Join(ItemOf(LBound.Column.Table, LBound.Column.Column), '=' + LBound.Value.ToUpper);
end;

destructor TEqualColumns.Destroy;
begin
  FParent.Free;
  inherited;
end;

function TEqualColumns.RootOf(const AItem: string): string;
begin
  Result:= AItem;
  var LUp: string;
  while FParent.TryGetValue(Result, LUp) do Result:= LUp;
end;

procedure TEqualColumns.Join(const AItem, AOther: string);
begin
  var LRoot: string:= RootOf(AItem);
  var LOther: string:= RootOf(AOther);
  if LRoot <> LOther then FParent.Add(LRoot, LOther);
end;

function TEqualColumns.Same(ATable: Integer; const AColumn: string; AOther: Integer; const AOtherColumn: string): Boolean;
begin
  Result:= RootOf(ItemOf(ATable, AColumn)) = RootOf(ItemOf(AOther, AOtherColumn));
end;

type
  { The check of one pair of tables. }
  TPairCheck = record
  strict private
    FQuery: TSqlQuery;
    FKeys: ISchemaKeys;
    FEqual: TEqualColumns;
    FBest: TSchemaForeignKey;
    FBestCount: Integer;
    FMissing: string;
    function IsBound(ATable: Integer; const AColumn: string): Boolean;
    function Take(const AKey: TSchemaForeignKey; AChild, AParent: Integer): Boolean;
    function CoversUnique(ATable, AOther: Integer): Boolean;
    function JoinedColumns(ATable, AOther: Integer): TArray<string>;
    function TargetOf(const ATable, AColumn: string): TArray<string>;
    function IsSibling(const AJoin: TSqlJoin): Boolean;
  public
    procedure Prepare(const AQuery: TSqlQuery; const AKeys: ISchemaKeys; const AEqual: TEqualColumns);
    function Run(const AJoin: TSqlJoin; out AMessage: string): Boolean;
  end;

procedure TPairCheck.Prepare(const AQuery: TSqlQuery; const AKeys: ISchemaKeys; const AEqual: TEqualColumns);
begin
  FQuery:= AQuery;
  FKeys:= AKeys;
  FEqual:= AEqual;
end;

function TPairCheck.IsBound(ATable: Integer; const AColumn: string): Boolean;
begin
  for var LBound: TSqlBound in FQuery.Bounds do
  begin
    if (LBound.Column.Table = ATable) and (LBound.Column.Column = AColumn) then Exit(True);
  end;
  Result:= False;
end;

{ True when the query joins the two by the whole key. Otherwise keeps the key of which it has the most columns. }
function TPairCheck.Take(const AKey: TSchemaForeignKey; AChild, AParent: Integer): Boolean;
begin
  var LCount: Integer:= 0;
  var LMissing: TArray<string>:= nil;
  for var I: Integer:= 0 to High(AKey.Columns) do
  begin
    if FEqual.Same(AChild, AKey.Columns[I], AParent, AKey.RefColumns[I]) then Inc(LCount)
    else if not (IsBound(AChild, AKey.Columns[I]) or IsBound(AParent, AKey.RefColumns[I])) then
      LMissing:= LMissing + [Format('%s.%s = %s.%s', [AKey.Table, AKey.Columns[I], AKey.RefTable, AKey.RefColumns[I]])];
  end;
  Result:= Length(LMissing) = 0;
  if Result or (LCount <= FBestCount) then Exit;
  FBest:= AKey;
  FBestCount:= LCount;
  FMissing:= string.Join(' AND ', LMissing);
end;

{ The columns of ATable that the query sets equal to a column of AOther. }
function TPairCheck.JoinedColumns(ATable, AOther: Integer): TArray<string>;
begin
  Result:= nil;
  for var LJoin: TSqlJoin in FQuery.Joins do
  begin
    if (LJoin.Left.Table = ATable) and (LJoin.Right.Table = AOther) then Result:= Result + [LJoin.Left.Column];
    if (LJoin.Right.Table = ATable) and (LJoin.Left.Table = AOther) then Result:= Result + [LJoin.Right.Column];
  end;
end;

{ The join names the columns of a unique key of ATable, at least one of them by a column of AOther: one of its rows matches. }
function TPairCheck.CoversUnique(ATable, AOther: Integer): Boolean;
begin
  Result:= False;
  var LJoined: TArray<string>:= JoinedColumns(ATable, AOther);
  for var LKey: TArray<string> in FKeys.UniqueKeysOf(FQuery.Tables[ATable].Name) do
  begin
    var LAll: Boolean:= True;
    var LIsJoined: Boolean:= False;
    for var LColumn: string in LKey do
    begin
      if MatchStr(LColumn, LJoined) then LIsJoined:= True
      else if not IsBound(ATable, LColumn) then LAll:= False;
    end;
    Result:= Result or (LAll and LIsJoined);
  end;
end;

{ The columns a column points to, as TABLE.COLUMN. }
function TPairCheck.TargetOf(const ATable, AColumn: string): TArray<string>;
begin
  Result:= nil;
  for var LKey: TSchemaForeignKey in FKeys.ForeignKeysOf(ATable) do
  begin
    var LAt: Integer:= IndexStr(AColumn, LKey.Columns);
    if LAt >= 0 then Result:= Result + [LKey.RefTable + '.' + LKey.RefColumns[LAt]];
  end;
end;

{ Two details of one master, joined by the master's key. }
function TPairCheck.IsSibling(const AJoin: TSqlJoin): Boolean;
begin
  Result:= False;
  var LOthers: TArray<string>:= TargetOf(FQuery.Tables[AJoin.Right.Table].Name, AJoin.Right.Column);
  for var LTarget: string in TargetOf(FQuery.Tables[AJoin.Left.Table].Name, AJoin.Left.Column) do
  begin
    if MatchStr(LTarget, LOthers) then Exit(True);
  end;
end;

{ ORDERS, or ORDERS O when the query gives it another name. }
function ShownTable(const ATable: TSqlQueryTable): string;
begin
  Result:= if ATable.Alias = ATable.Name then ATable.Name else ATable.Name + ' ' + ATable.Alias;
end;

function KeyText(const AKey: TSchemaForeignKey): string;
begin
  Result:= '';
  for var I: Integer:= 0 to High(AKey.Columns) do
    Result:= Result + (if I = 0 then '' else ' AND ') + Format('%s.%s = %s.%s', [AKey.Table, AKey.Columns[I], AKey.RefTable, AKey.RefColumns[I]]);  // dl:ok concat-in-loop@28ae -- the few columns of a key
end;

function TPairCheck.Run(const AJoin: TSqlJoin; out AMessage: string): Boolean;
begin
  AMessage:= '';
  FBest:= Default(TSchemaForeignKey);
  FBestCount:= -1;
  FMissing:= '';
  var LLeft: TSqlQueryTable:= FQuery.Tables[AJoin.Left.Table];
  var LRight: TSqlQueryTable:= FQuery.Tables[AJoin.Right.Table];
  for var LKey: TSchemaForeignKey in FKeys.ForeignKeysOf(LLeft.Name) do
  begin
    if (LKey.RefTable = LRight.Name) and Take(LKey, AJoin.Left.Table, AJoin.Right.Table) then Exit(False);
  end;
  for var LKey: TSchemaForeignKey in FKeys.ForeignKeysOf(LRight.Name) do
  begin
    if (LKey.RefTable = LLeft.Name) and Take(LKey, AJoin.Right.Table, AJoin.Left.Table) then Exit(False);
  end;
  if FBestCount < 0 then Exit(False);
  if CoversUnique(AJoin.Left.Table, AJoin.Right.Table) or CoversUnique(AJoin.Right.Table, AJoin.Left.Table) then Exit(False);
  if FBestCount > 0 then AMessage:= Format(MSG_PART, [ShownTable(LLeft), ShownTable(LRight), FBest.Name, FMissing])
  else if not IsSibling(AJoin) then
    AMessage:= Format(MSG_OTHER, [ShownTable(LLeft), ShownTable(LRight), Format('%s.%s = %s.%s', [LLeft.Alias, AJoin.Left.Column, LRight.Alias,
      AJoin.Right.Column]), FBest.Name, KeyText(FBest)]);
  Result:= AMessage <> '';
end;

function FindJoinsOffKey(const AQuery: TSqlQuery; const AKeys: ISchemaKeys): TArray<TSqlHit>;
begin
  Result:= nil;
  if not AQuery.Certain or (Length(AQuery.Joins) = 0) then Exit;
  var LSeen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    var LEqual: TEqualColumns:= TEqualColumns.Create(AQuery);
    try
      var LCheck: TPairCheck:= Default(TPairCheck);
      LCheck.Prepare(AQuery, AKeys, LEqual);
      for var LJoin: TSqlJoin in AQuery.Joins do
      begin
        var LFirst: Integer:= if LJoin.Left.Table < LJoin.Right.Table then LJoin.Left.Table else LJoin.Right.Table;
        if not LSeen.TryAdd(Format('%d-%d', [LFirst, LJoin.Left.Table + LJoin.Right.Table]), True) then Continue;
        var LMessage: string;
        if LCheck.Run(LJoin, LMessage) then Result:= Result + [SqlHit(RULE_JOIN_KEY, LJoin.Left.Token, LMessage)];
      end;
    finally
      LEqual.Free;
    end;
  finally
    LSeen.Free;
  end;
end;

end.