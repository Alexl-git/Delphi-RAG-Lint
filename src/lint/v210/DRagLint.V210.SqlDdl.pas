unit DRagLint.V210.SqlDdl;

{ 2.1 lane RULESCHEMA -- the tables a set of SQL texts creates, and the checks on them:
    sql-table-without-primary-key
    sql-date-primary-key      -- a date or time as the only key column
    sql-foreign-key-missing   -- a column named after another table's key, with no constraint
    sql-list-in-column        -- a text column named as a list
  Keys are gathered from every text first, because scripts often create the tables in one file and the keys in another;
  the field repository adds the keys of the live database. A table whose text has a computed part is left out. }

interface

uses
  System.Generics.Collections
  , FireDAC.Comp.Client
  , DRagLint.V200.SqlShape
  , DRagLint.V210.SqlScript
  ;

const
  /// <summary>A table with no key.</summary>
  RULE_SQL_NO_KEY = 'sql-table-without-primary-key';
  /// <summary>A primary key that is a date or a time.</summary>
  RULE_SQL_DATE_KEY = 'sql-date-primary-key';
  /// <summary>A reference to another table with no FOREIGN KEY.</summary>
  RULE_SQL_NO_FK = 'sql-foreign-key-missing';

type
  /// <summary>One column of a CREATE TABLE.</summary>
  TDdlColumn = record
    /// <summary>The name, upper case unless quoted.</summary>
    Name    : string;
    /// <summary>The type or domain name in upper case.</summary>
    TypeName: string;
    /// <summary>Where the name stands.</summary>
    Token   : TSqlToken;
  end;

  /// <summary>One CREATE TABLE.</summary>
  TDdlTable = record
    /// <summary>The name, upper case unless quoted.</summary>
    Name    : string;
    /// <summary>Where the name stands.</summary>
    Token   : TSqlToken;
    /// <summary>The text it comes from, as given to Add.</summary>
    Source  : Integer;
    /// <summary>True for IF NOT EXISTS: no Firebird table, and SQLite gives each row a number of its own.</summary>
    HasRowId: Boolean;
    /// <summary>Its columns, computed ones left out.</summary>
    Columns : TArray<TDdlColumn>;
  end;

  /// <summary>The tables, keys and domains of a set of SQL texts.</summary>
  /// <remarks>
  /// Add every text first, then Check each. Not thread-safe.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V210.SchemaRules.pas) ?, DRagLint.V210.SchemaRules.CheckScripts (DRagLint.V210.SchemaRules.pas), DRagLint.V210.SchemaRules.CheckTexts (DRagLint.V210.SchemaRules.pas), DRagLint.V210.SchemaRules.TFileTexts.Check (DRagLint.V210.SchemaRules.pas) ?, DRagLint.V210.SchemaRules.TFileTexts.Feed (DRagLint.V210.SchemaRules.pas) ?</para>
  /// <para>Used in units: DRagLint.V210.SchemaRules</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSqlTables = class  // dl:ok high-response@43db -- RULESCHEMA: one reader for all DDL statements; the parts share the dictionaries
  strict private
    FTables : TList<TDdlTable>;
    FKeys   : TDictionary<string, TArray<string>>;  // table -> its primary key columns
    FUnique : TDictionary<string, Boolean>;         // tables with a UNIQUE constraint or index
    FForeign: TDictionary<string, Boolean>;         // TABLE.COLUMN of every column in a FOREIGN KEY
    FParents: TDictionary<string, string>;          // a FOREIGN KEY column -> the one table it refers to, '' = several
    FDomains: TDictionary<string, string>;          // domain -> type
    procedure AddKey(const ATable: string; const AColumns: TArray<string>);
    procedure AddForeign(const ATable: string; const AColumns: TArray<string>; const AParent: string);
    procedure Constraint(const ATable: string; const ASql: TSqlTokens; AFirst, ALast: Integer);
    procedure Column(var ATable: TDdlTable; const ASql: TSqlTokens; AFirst, ALast: Integer);
    procedure Item(var ATable: TDdlTable; const ASql: TSqlTokens; AFirst, ALast: Integer);
    procedure CreateTable(const ASql: TSqlTokens; ASource: Integer);
    procedure AlterTable(const ASql: TSqlTokens);
    procedure CreateUniqueIndex(const ASql: TSqlTokens);
    procedure CreateDomain(const ASql: TSqlTokens);
    function BaseType(const AType: string): string;
    function ParentOf(const ATable: TDdlTable; const AColumn: TDdlColumn): string;
    function CheckKey(const ATable: TDdlTable): TArray<TSqlHit>;
    function CheckColumns(const ATable: TDdlTable): TArray<TSqlHit>;
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>Reads the DDL of one text.</summary>
    /// <param name="ASource">A number for the text; Check takes it again.</param>
    /// <param name="AStatements">Its statements.</param>
    procedure Add(ASource: Integer; const AStatements: TArray<TSqlTokens>);
    /// <summary>Adds the keys a field repository read from the database.</summary>
    /// <param name="ARepo">An open repository.</param>
    /// <remarks>
    /// They only silence findings: the script may be older than the database.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V210.SchemaRules.CheckScripts (DRagLint.V210.SchemaRules.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.AddOrSetValue, System.SysUtils.Trim, System.SysUtils.UpperCase/1</para>
    /// <para>Reads: FForeign, FUnique</para>
    /// <para>SQL: reads DL_CONSTRAINT_COLUMNS, DL_CONSTRAINTS</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="System.SysUtils.UpperCase"/>
    /// <seealso cref="DRagLint.V210.SqlDdl.TSqlTables.Add"/>
    /// <seealso cref="DRagLint.V210.SqlDdl.TSqlTables.AddForeign"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AddRepository(ARepo: TFDConnection);
    /// <summary>Tells whether the texts create a table.</summary>
    /// <returns>False when Check has nothing to do.</returns>
    function HasTables: Boolean;
    /// <summary>The findings in one text.</summary>
    /// <param name="ASource">The number given to Add.</param>
    /// <returns>The hits of all rules; nil when none.</returns>
    function Check(ASource: Integer): TArray<TSqlHit>;
  end;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.RegularExpressions
  , Data.DB
  , DRagLint.V210.SqlQuery // dl:unit DRagLint.V210.SqlQuery accepted -- one rule id for both shapes of the list-in-a-column rule (query and DDL)
  ;

const
  MSG_NO_KEY = 'Table %s has no primary key: a row cannot be addressed safely and can be stored twice -- add a PRIMARY KEY.';
  MSG_DATE_KEY = 'The primary key of %s is %s, a %s: two rows of the same moment collide, and rounding makes a row hard to find again -- use a number from a sequence.';
  MSG_NO_FK = 'Column %s has the name and the type of the key of %s and no FOREIGN KEY: the database accepts values that do not exist there -- add the constraint.';
  MSG_LIST_COLUMN = 'Column %s holds a list of values in one text: no index or foreign key can work on the single values -- use a table with one row per value.';

  DATE_TYPES: array[0..5] of string = ('DATE', 'TIME', 'TIMESTAMP', 'DATETIME', 'DATETIME2', 'SMALLDATETIME');
  TEXT_TYPES: array[0..8] of string = ('CHAR', 'CHARACTER', 'VARCHAR', 'NCHAR', 'NVARCHAR', 'VARCHAR2', 'CSTRING', 'BLOB', 'TEXT');
  CONSTRAINT_WORDS: array[0..6] of string = ('CONSTRAINT', 'PRIMARY', 'FOREIGN', 'UNIQUE', 'CHECK', 'EXCLUDE', 'LIKE');
  LIST_NAME = '(_IDS|IDLIST|_ID_LIST|_LIST|_CSV)$';
  DAY_TABLE = 'CALENDAR|HOLIDAY|DAILY|DAYS?$|DATES?$';  // one row per day: the date is the natural key
  ID_NAME = 'ID';
  REFERENCE_END = '_ID';

  AFTER_VERB = 2;      // CREATE TABLE <2>, ALTER TABLE <2>, CREATE DOMAIN <2>
  IF_NOT_EXISTS = 3;   // its number of words
  CONSTRAINT_NAME = 2; // the tokens of CONSTRAINT N
  DOTTED = 2;          // the tokens of one more step in A.B

{ The names in the bracket group at AOpen: (A, B DESC). }
function NamesIn(const ASql: TSqlTokens; AOpen: Integer): TArray<string>;
begin
  Result:= nil;
  if not TokenAt(ASql, AOpen).IsSymbol('(') then Exit;
  for var I: Integer:= AOpen + 1 to GroupEnd(ASql, AOpen) - 1 do
    if IsNameToken(ASql[I]) and (ASql[I - 1].IsSymbol('(') or ASql[I - 1].IsSymbol(',')) then Result:= Result + [SqlNameOf(ASql[I])];
end;

{ The first opening bracket in AFirst..ALast; ALast + 1 when there is none. }
function OpenAfter(const ASql: TSqlTokens; AFirst, ALast: Integer): Integer;
begin
  Result:= AFirst;
  while (Result <= ALast) and (not ASql[Result].IsSymbol('(')) do Inc(Result);
end;

function HasWord(const ASql: TSqlTokens; AFirst, ALast: Integer; const AWord: string): Boolean;
begin
  for var I: Integer:= AFirst to ALast do
    if ASql[I].IsWord(AWord) then Exit(True);
  Result:= False;
end;

{ AAt on the first word of a possibly qualified name: moves it to the last one. }
function TableName(const ASql: TSqlTokens; var AAt: Integer): string;
begin
  while TokenAt(ASql, AAt + 1).IsSymbol('.') do Inc(AAt, DOTTED);
  Result:= SqlNameOf(TokenAt(ASql, AAt));
end;

{ ---- TSqlTables ---- }

constructor TSqlTables.Create;
begin
  inherited Create;
  FTables := TList<TDdlTable>.Create;
  FKeys   := TDictionary<string, TArray<string>>.Create;
  FUnique := TDictionary<string, Boolean>.Create;
  FForeign:= TDictionary<string, Boolean>.Create;
  FParents:= TDictionary<string, string>.Create;
  FDomains:= TDictionary<string, string>.Create;
end;

destructor TSqlTables.Destroy;
begin
  FDomains.Free;
  FParents.Free;
  FForeign.Free;
  FUnique.Free;
  FKeys.Free;
  FTables.Free;
  inherited;
end;

procedure TSqlTables.AddKey(const ATable: string; const AColumns: TArray<string>);
begin
  if Length(AColumns) > 0 then FKeys.AddOrSetValue(ATable, AColumns);
end;

procedure TSqlTables.AddForeign(const ATable: string; const AColumns: TArray<string>; const AParent: string);
var
  Known: string;
begin
  for var Name: string in AColumns do
  begin
    FForeign.AddOrSetValue(ATable + '.' + Name, True);
    if not FParents.TryGetValue(Name, Known) then FParents.Add(Name, AParent)
    else if Known <> AParent then FParents[Name]:= '';
  end;
end;

{ The table after REFERENCES; '' when there is none. }
function ReferencedTable(const ASql: TSqlTokens; AFirst, ALast: Integer): string;
begin
  Result:= '';
  for var I: Integer:= AFirst to ALast do
    if ASql[I].IsWord('REFERENCES') then
    begin
      var At: Integer:= I + 1;
      Exit(TableName(ASql, At));
    end;
end;

{ [CONSTRAINT N] PRIMARY KEY (..) / UNIQUE (..) / FOREIGN KEY (..); anything else says nothing here. }
procedure TSqlTables.Constraint(const ATable: string; const ASql: TSqlTokens; AFirst, ALast: Integer);
begin
  var At: Integer:= if TokenAt(ASql, AFirst).IsWord('CONSTRAINT') then AFirst + CONSTRAINT_NAME else AFirst;
  var Kind: TSqlToken:= TokenAt(ASql, At);
  var Columns: TArray<string>:= NamesIn(ASql, OpenAfter(ASql, At, ALast));
  if Kind.IsWord('PRIMARY') then AddKey(ATable, Columns)
  else if Kind.IsWord('UNIQUE') then FUnique.AddOrSetValue(ATable, True)
  else if Kind.IsWord('FOREIGN') then AddForeign(ATable, Columns, ReferencedTable(ASql, At, ALast));
end;

procedure TSqlTables.Column(var ATable: TDdlTable; const ASql: TSqlTokens; AFirst, ALast: Integer);
var
  Col: TDdlColumn;
begin
  if HasWord(ASql, AFirst + 1, ALast, 'COMPUTED') then Exit;
  if HasWord(ASql, AFirst + 1, ALast, 'GENERATED') and (not HasWord(ASql, AFirst + 1, ALast, 'IDENTITY')) then Exit;
  Col.Token   := ASql[AFirst];
  Col.Name    := SqlNameOf(Col.Token);
  Col.TypeName:= if AFirst < ALast then SqlNameOf(ASql[AFirst + 1]) else '';
  if HasWord(ASql, AFirst + 1, ALast, 'PRIMARY') then AddKey(ATable.Name, [Col.Name]);
  if HasWord(ASql, AFirst + 1, ALast, 'UNIQUE') then FUnique.AddOrSetValue(ATable.Name, True);
  if HasWord(ASql, AFirst + 1, ALast, 'REFERENCES') then AddForeign(ATable.Name, [Col.Name], ReferencedTable(ASql, AFirst, ALast));
  ATable.Columns:= ATable.Columns + [Col];
end;

procedure TSqlTables.Item(var ATable: TDdlTable; const ASql: TSqlTokens; AFirst, ALast: Integer);
begin
  if AFirst > ALast then Exit;
  if InWords(ASql[AFirst], CONSTRAINT_WORDS) then Constraint(ATable.Name, ASql, AFirst, ALast)
  else if IsNameToken(ASql[AFirst]) then Column(ATable, ASql, AFirst, ALast);
end;

{ CREATE TABLE N (..). Temporary, virtual and external tables and CREATE TABLE .. AS need no key. }
procedure TSqlTables.CreateTable(const ASql: TSqlTokens; ASource: Integer);
var
  Table: TDdlTable;
begin
  for var T: TSqlToken in ASql do
    if T.Kind = stkHole then Exit;
  var At: Integer:= AFTER_VERB;
  Table:= Default(TDdlTable);
  Table.HasRowId:= TokenAt(ASql, At).IsWord('IF');
  if Table.HasRowId then Inc(At, IF_NOT_EXISTS);
  Table.Source:= ASource;
  Table.Name  := TableName(ASql, At);
  Table.Token := TokenAt(ASql, At);
  var Last: Integer:= GroupEnd(ASql, At + 1);
  if (Table.Name = '') or (not TokenAt(ASql, At + 1).IsSymbol('(')) or (Last >= Length(ASql)) then Exit;
  var First: Integer:= At + AFTER_VERB;
  At:= First;
  while At <= Last do
    if ASql[At].IsSymbol('(') then At:= GroupEnd(ASql, At) + 1
    else
    begin
      if ASql[At].IsSymbol(',') or (At = Last) then
      begin
        Item(Table, ASql, First, At - 1);
        First:= At + 1;
      end;
      Inc(At);
    end;
  if Length(Table.Columns) > 0 then FTables.Add(Table);
end;

{ ALTER TABLE N ADD [CONSTRAINT C] PRIMARY KEY (..), ADD .. }
procedure TSqlTables.AlterTable(const ASql: TSqlTokens);
begin
  var At: Integer:= AFTER_VERB;
  var Name: string:= TableName(ASql, At);
  for var I: Integer:= At + 1 to High(ASql) do
    if InWords(ASql[I], ['PRIMARY', 'UNIQUE', 'FOREIGN']) then Constraint(Name, ASql, I, High(ASql));
end;

{ CREATE UNIQUE [ASC | DESC] INDEX I ON N (..) is a key as well. }
procedure TSqlTables.CreateUniqueIndex(const ASql: TSqlTokens);
begin
  for var I: Integer:= AFTER_VERB to High(ASql) do
    if ASql[I].IsWord('ON') then
    begin
      var At: Integer:= I + 1;
      FUnique.AddOrSetValue(TableName(ASql, At), True);
      Exit;
    end;
end;

procedure TSqlTables.CreateDomain(const ASql: TSqlTokens);
begin
  var At: Integer:= AFTER_VERB + 1;
  if TokenAt(ASql, At).IsWord('AS') then Inc(At);
  FDomains.AddOrSetValue(SqlNameOf(TokenAt(ASql, AFTER_VERB)), SqlNameOf(TokenAt(ASql, At)));
end;

procedure TSqlTables.Add(ASource: Integer; const AStatements: TArray<TSqlTokens>);
begin
  for var Sql: TSqlTokens in AStatements do
  begin
    var Verb: TSqlToken:= TokenAt(Sql, 0);
    var What: TSqlToken:= TokenAt(Sql, 1);
    if Verb.IsWord('ALTER') and What.IsWord('TABLE') then AlterTable(Sql)
    else if not InWords(Verb, ['CREATE', 'RECREATE']) then Continue
    else if What.IsWord('TABLE') then CreateTable(Sql, ASource)
    else if What.IsWord('UNIQUE') then CreateUniqueIndex(Sql)
    else if What.IsWord('DOMAIN') then CreateDomain(Sql);
  end;
end;

procedure TSqlTables.AddRepository(ARepo: TFDConnection);
begin
  var Query: TFDQuery:= TFDQuery.Create(nil);
  try
    Query.Connection:= ARepo;
    Query.Open('SELECT C."TABLE_NAME", C."KIND", S."COLUMN_NAME" FROM "DL_CONSTRAINTS" C JOIN "DL_CONSTRAINT_COLUMNS" S ' +  // dl:ok path-traversal@bbdb -- RULESCHEMA: a SQL text, no path
      'ON S."CONSTRAINT_NAME" = C."CONSTRAINT_NAME"');
    var TableField: TField:= Query.FieldByName('TABLE_NAME');
    var KindField: TField:= Query.FieldByName('KIND');
    var ColumnField: TField:= Query.FieldByName('COLUMN_NAME');
    while not Query.Eof do
    begin
      var Table: string:= UpperCase(Trim(TableField.AsString));
      if Trim(KindField.AsString) = 'FK' then FForeign.AddOrSetValue(Table + '.' + UpperCase(Trim(ColumnField.AsString)), True)
      else FUnique.AddOrSetValue(Table, True);
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

function TSqlTables.HasTables: Boolean;
begin
  Result:= FTables.Count > 0;
end;

function TSqlTables.BaseType(const AType: string): string;
begin
  if not FDomains.TryGetValue(AType, Result) then Result:= AType;
end;

function TSqlTables.CheckKey(const ATable: TDdlTable): TArray<TSqlHit>;
var
  Key: TArray<string>;
begin
  Result:= nil;
  if not FKeys.TryGetValue(ATable.Name, Key) then
  begin
    if not (ATable.HasRowId or FUnique.ContainsKey(ATable.Name)) then Result:= [SqlHit(RULE_SQL_NO_KEY, ATable.Token, Format(MSG_NO_KEY, [ATable.Name]))];
    Exit;
  end;
  if Length(Key) <> 1 then Exit;
  var DayTable: Boolean:= TRegEx.IsMatch(ATable.Name, DAY_TABLE);
  for var Col: TDdlColumn in ATable.Columns do
  begin
    var Kind: string:= BaseType(Col.TypeName);
    if (Col.Name = Key[0]) and MatchStr(Kind, DATE_TYPES) and ((Kind <> 'DATE') or (not DayTable)) then
      Result:= Result + [SqlHit(RULE_SQL_DATE_KEY, Col.Token, Format(MSG_DATE_KEY, [ATable.Name, Col.Name, Kind]))];
  end;
end;

{ The one table whose key the column must refer to; '' when none or more than one fits. Either a column of the same name has
  a FOREIGN KEY to it in another table, or the column is named TABLE_ID. The types must agree. }
function TSqlTables.ParentOf(const ATable: TDdlTable; const AColumn: TDdlColumn): string;
var
  Key: TArray<string>;
begin
  Result:= '';
  var Known: string:= '';
  if not (AColumn.Name.EndsWith(ID_NAME) and FParents.TryGetValue(AColumn.Name, Known)) then Known:= '';
  var Stem: string:= if AColumn.Name.EndsWith(REFERENCE_END) then Copy(AColumn.Name, 1, Length(AColumn.Name) - Length(REFERENCE_END)) else '';
  for var Parent: TDdlTable in FTables do
  begin
    if (Parent.Name = ATable.Name) or (Parent.Name = Result) or (not FKeys.TryGetValue(Parent.Name, Key)) or (Length(Key) <> 1) then Continue;
    var SameName: Boolean:= (Key[0] = AColumn.Name) and (Parent.Name = Known);
    var ByTable : Boolean:= (Key[0] = ID_NAME) and (Stem <> '') and MatchStr(Parent.Name, [Stem, Stem + 'S', Stem + 'ES']);
    if not (SameName or ByTable) then Continue;
    for var Col: TDdlColumn in Parent.Columns do
      if (Col.Name = Key[0]) and (BaseType(Col.TypeName) = BaseType(AColumn.TypeName)) then
      begin
        if Result <> '' then Exit('');
        Result:= Parent.Name;
      end;
  end;
end;

function TSqlTables.CheckColumns(const ATable: TDdlTable): TArray<TSqlHit>;
var
  Key: TArray<string>;
begin
  Result:= nil;
  if not FKeys.TryGetValue(ATable.Name, Key) then Key:= nil;
  var ListRx: TRegEx:= TRegEx.Create(LIST_NAME);
  for var Col: TDdlColumn in ATable.Columns do
  begin
    if MatchStr(BaseType(Col.TypeName), TEXT_TYPES) and ListRx.IsMatch(Col.Name) then
      Result:= Result + [SqlHit(RULE_SQL_LIST, Col.Token, Format(MSG_LIST_COLUMN, [Col.Name]))];
    { a schema without any FOREIGN KEY does not use them }
    if (FForeign.Count = 0) or FForeign.ContainsKey(ATable.Name + '.' + Col.Name) or ((Length(Key) = 1) and (Key[0] = Col.Name)) then Continue;
    var Parent: string:= ParentOf(ATable, Col);
    if Parent <> '' then Result:= Result + [SqlHit(RULE_SQL_NO_FK, Col.Token, Format(MSG_NO_FK, [Col.Name, Parent]))];
  end;
end;

function TSqlTables.Check(ASource: Integer): TArray<TSqlHit>;
begin
  Result:= nil;
  for var Table: TDdlTable in FTables do
    if Table.Source = ASource then Result:= Result + CheckKey(Table) + CheckColumns(Table);
end;

end.
