unit DRagLint.V314.UnindexedSearch;

{ drag-lint 2.14, repository rule schema-search-without-index: a query searches a table by a column that no index of the table starts
  with, or takes its first rows in the order of such a column. }

interface

uses
  DRagLint.FieldRepo.SchemaFactsEx
  , DRagLint.V210.SqlScript
  , DRagLint.V314.SqlSearch
  ;

const
  /// <summary>A search the database can only answer by reading the whole table.</summary>
  RULE_NO_INDEX = 'schema-search-without-index';

/// <summary>The searches of one query that no index serves.</summary>
/// <param name="AQuery">The query.</param>
/// <param name="AFacts">The columns, keys and indexes of the field repository.</param>
/// <returns>At most one hit per table; nil when none.</returns>
/// <remarks>Silent as soon as one condition of the query can use an index or names an indexed column in an expression, when the indexes of
/// one of its tables are not known, when a column of a table with an expression index stands in an expression, and when the query is not certain. ORDER BY counts only in a query
/// without WHERE that asks for its first rows: to read and sort everything the database needs no index. A search by nothing but BOOLEAN
/// columns is left out: an index with two values helps little.</remarks>
function FindUnindexedSearches(const AQuery: TSqlQuery; const AFacts: ISchemaFacts): TArray<TSqlHit>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  ;

const
  MSG_WHERE = 'WHERE searches %s by %s, but no index of %s starts with %s (field repository): the database reads %s';
  ONE_TABLE = 'the whole table';
  SEVERAL_TABLES = 'a whole table, this one or one that is joined to it';
  MSG_ORDER = 'ORDER BY %s.%s in a query for the first rows, but no index of %s starts with %s (field repository): the database reads and sorts the ' +
    'whole table';

{ Every table of the query with its indexes known, and no expression that an expression index could serve. }
function IsReadable(const AQuery: TSqlQuery; const AFacts: ISchemaFacts): Boolean;
begin
  if not AQuery.Certain then Exit(False);
  for var LTable: TSqlQueryTable in AQuery.Tables do
  begin
    if not (LTable.Known and AFacts.Keys.KnowsIndexes(LTable.Name)) then Exit(False);
  end;
  for var LUse: TSqlColumnUse in AQuery.Others do
  begin
    var LTable: string:= AQuery.Tables[LUse.Table].Name;
    if AFacts.Keys.HasExpressionIndex(LTable) or AFacts.Keys.IndexStartsWith(LTable, LUse.Column) then Exit(False);
  end;
  Result:= True;
end;

{ An index serves the condition: every column of it, when it has an OR. }
function IsServed(const AQuery: TSqlQuery; const AFacts: ISchemaFacts; const AColumns: TArray<TSqlColumnUse>): Boolean;
begin
  for var LUse: TSqlColumnUse in AColumns do
  begin
    if not AFacts.Keys.IndexStartsWith(AQuery.Tables[LUse.Table].Name, LUse.Column) then Exit(False);
  end;
  Result:= True;
end;

function IsBoolean(const AFacts: ISchemaFacts; const ATable, AColumn: string): Boolean;
begin
  var LFact: TSchemaColumn;
  Result:= AFacts.FindColumn(ATable, AColumn, LFact) and (LFact.Group = scgBoolean);
end;

{ The columns of ATable no index starts with, in the order of the text. }
function ColumnsOf(const AQuery: TSqlQuery; const AFacts: ISchemaFacts; ATable: Integer): TArray<TSqlColumnUse>;
begin
  Result:= nil;
  var LNames: TArray<string>:= nil;
  for var LSearch: TArray<TSqlColumnUse> in AQuery.Searches do
  begin
    for var LUse: TSqlColumnUse in LSearch do
    begin
      if (LUse.Table <> ATable) or MatchStr(LUse.Column, LNames) then Continue;
      if AFacts.Keys.IndexStartsWith(AQuery.Tables[ATable].Name, LUse.Column) or IsBoolean(AFacts, AQuery.Tables[ATable].Name, LUse.Column) then Continue;
      LNames:= LNames + [LUse.Column];
      Result:= Result + [LUse];
    end;
  end;
end;

function NamesOf(const AColumns: TArray<TSqlColumnUse>; const AGlue: string): string;
begin
  var LNames: TArray<string>:= nil;
  for var LUse: TSqlColumnUse in AColumns do LNames:= LNames + [LUse.Column];
  Result:= string.Join(AGlue, LNames);
end;

function FindUnindexedSearches(const AQuery: TSqlQuery; const AFacts: ISchemaFacts): TArray<TSqlHit>;
begin
  Result:= nil;
  if not IsReadable(AQuery, AFacts) then Exit;
  for var LSearch: TArray<TSqlColumnUse> in AQuery.Searches do
  begin
    if IsServed(AQuery, AFacts, LSearch) then Exit;
  end;
  for var I: Integer:= 0 to High(AQuery.Tables) do
  begin
    var LTable: string:= AQuery.Tables[I].Name;
    var LColumns: TArray<TSqlColumnUse>:= ColumnsOf(AQuery, AFacts, I);
    if Length(LColumns) = 0 then Continue;
    Result:= Result + [SqlHit(RULE_NO_INDEX, LColumns[0].Token, Format(MSG_WHERE, [LTable, NamesOf(LColumns, ', '), LTable, NamesOf(LColumns, ' or '),
      if Length(AQuery.Tables) = 1 then ONE_TABLE else SEVERAL_TABLES]))];
  end;
  if AQuery.HasWhere or not AQuery.Limited or (Length(AQuery.Tables) <> 1) or (AQuery.Order.Table < 0) then Exit;
  var LOnly: string:= AQuery.Tables[0].Name;
  if not AFacts.Keys.IndexStartsWith(LOnly, AQuery.Order.Column) then
    Result:= Result + [SqlHit(RULE_NO_INDEX, AQuery.Order.Token, Format(MSG_ORDER, [LOnly, AQuery.Order.Column, LOnly, AQuery.Order.Column]))];
end;

end.