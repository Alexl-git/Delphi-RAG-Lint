unit DRagLint.Report.ChangePreview.Sql;

{ drag-lint 2.15 -- lane PREVIEW315: what one SQL text does with one column of one table. Text in, records out; no index.

  Sure is a use where the SQL itself says the table: the column behind the table or its alias, or alone in a SELECT that reads the
  table (a name two tables of one SELECT have would be refused by the database). Everything else that names the column is given as
  not sure: a piece of a statement, a name the program puts in, a query over a derived table, a procedure body, a CREATE or ALTER. }

interface

type
  /// <summary>What a SQL text does with the column.</summary>
  TSqlColumnUse = (scuReads, scuWrites, scuInsertWithout, scuAll);

  /// <summary>One use.</summary>
  TSqlColumnHit = record
    /// <summary>What it does.</summary>
    Use: TSqlColumnUse;
    /// <summary>The text says that it is the column of this table.</summary>
    Sure: Boolean;
    /// <summary>First character of it, 1-based.</summary>
    Pos: Integer;
    /// <summary>For scuAll: the statement is an INSERT without a column list, not a SELECT *.</summary>
    IsInsert: Boolean;
  end;

/// <summary>The uses of a column in a SQL text.</summary>
/// <param name="pSql">One or more statements, or a piece of one; may hold SQL_HOLE.</param>
/// <param name="pTable">The table, upper case.</param>
/// <param name="pColumn">The column, upper case.</param>
/// <returns>At most one per kind of use: the first sure one, else the first. nil when the text neither names the column nor takes all
/// columns of the table.</returns>
function SqlColumnHits(const pSql, pTable, pColumn: string): TArray<TSqlColumnHit>;

implementation

uses
  System.SysUtils, DRagLint.V200.SqlShape, DRagLint.V210.SqlScript;

type
  { A table a SELECT, UPDATE, DELETE or INSERT names; Name = '' for a derived table or a name the text does not hold. }
  TTableRef = record
    Name: string;
    Alias: string;
    Scope: Integer;
  end;

  { One statement. A scope is a SELECT in brackets; the statement itself is scope 0. }
  TStatementReader = class
  strict private
    FTokens: TSqlTokens;
    FTable: string;
    FColumn: string;
    FScopes: TArray<Integer>;
    FTables: TArray<TTableRef>;
    FIsTableName: TArray<Boolean>;
    FIsModule: Boolean;
    FIsDdl: Boolean;
    FHits: TArray<TSqlColumnHit>;
    procedure FindScopes;
    procedure FindTables;
    function ReadTable(pFrom: Integer): Integer;
    function NamesTable: Boolean;
    function NamedAnywhere: Boolean;
    function HasUnknownTable(pScope: Integer): Boolean;
    function ReadsTable(pScope: Integer): Boolean;
    function IsSure(pIndex: Integer; out pOther: Boolean): Boolean;
    function IsWritten(pIndex: Integer): Boolean;
    procedure Add(pUse: TSqlColumnUse; pSure: Boolean; pPos: Integer; pIsInsert: Boolean = False);
    procedure ReadStars;
    function ReadInsert: Boolean;
  public
    constructor Create(const pTokens: TSqlTokens; const pTable, pColumn: string);
    function Read: TArray<TSqlColumnHit>;
  end;

const
  QUALIFIED_LENGTH = 3; { ALIAS . COLUMN }
  NO_ALIAS: array[0..29] of string = ('WHERE', 'JOIN', 'LEFT', 'RIGHT', 'INNER', 'OUTER', 'FULL', 'CROSS', 'NATURAL', 'ON', 'USING', 'SET',
    'ORDER', 'GROUP', 'HAVING', 'UNION', 'PLAN', 'ROWS', 'FETCH', 'OFFSET', 'FOR', 'WITH', 'VALUES', 'SELECT', 'RETURNING', 'MATCHING',
    'WHEN', 'DEFAULT', 'LIMIT', 'WINDOW');
  FROM_ENDS: array[0..14] of string = ('WHERE', 'ON', 'USING', 'ORDER', 'GROUP', 'HAVING', 'UNION', 'PLAN', 'ROWS', 'FETCH', 'OFFSET', 'SET', 'VALUES',
    'RETURNING', 'LIMIT');
  DDL_WORDS: array[0..5] of string = ('CREATE', 'ALTER', 'RECREATE', 'DROP', 'COMMENT', 'GRANT');
  NO_SCOPE = 0;

constructor TStatementReader.Create(const pTokens: TSqlTokens; const pTable, pColumn: string);
begin
  inherited Create;
  FTokens:= pTokens;
  FTable:= pTable;
  FColumn:= pColumn;
  SetLength(FScopes, Length(FTokens));
  SetLength(FIsTableName, Length(FTokens));
end;

{ The number of the bracket that opens the innermost SELECT around a token, plus one. }
procedure TStatementReader.FindScopes;
begin
  var Open: TArray<Integer>:= [NO_SCOPE];
  for var I: Integer:= 0 to High(FTokens) do
  begin
    var Top: Integer:= Open[High(Open)];
    if FTokens[I].IsSymbol('(') then
      Open:= Open + [if TokenAt(FTokens, I + 1).IsWord('SELECT') then I + 1 else Top]
    else if FTokens[I].IsSymbol(')') and (Length(Open) > 1) then
      SetLength(Open, High(Open));
    FScopes[I]:= Open[High(Open)];
  end;
end;

{ Reads one table with its alias; the index behind it. }
function TStatementReader.ReadTable(pFrom: Integer): Integer;
var
  Ref: TTableRef;
begin
  Ref:= Default(TTableRef);
  Ref.Scope:= FScopes[pFrom - 1];
  Result:= pFrom;
  var Token: TSqlToken:= TokenAt(FTokens, Result);
  if Token.IsSymbol('(') then
    Result:= GroupEnd(FTokens, Result) + 1
  else if IsNameToken(Token) then
  begin
    Ref.Name:= SqlNameOf(Token);
    FIsTableName[Result]:= True;
    Inc(Result);
    { a procedure: its columns are its own }
    if TokenAt(FTokens, Result).IsSymbol('(') and not TokenAt(FTokens, pFrom - 1).IsWord('INTO') then
    begin
      Ref.Name:= '';
      Result:= GroupEnd(FTokens, Result) + 1;
    end;
  end
  else
    Inc(Result);
  if TokenAt(FTokens, Result).IsWord('AS') then Inc(Result);
  Token:= TokenAt(FTokens, Result);
  if IsNameToken(Token) and not InWords(Token, NO_ALIAS) then
  begin
    Ref.Alias:= SqlNameOf(Token);
    FIsTableName[Result]:= True;
    Inc(Result);
  end;
  FTables:= FTables + [Ref];
end;

procedure TStatementReader.FindTables;
begin
  var I: Integer:= 0;
  while I <= High(FTokens) do
  begin
    var InFrom: Boolean:= FTokens[I].IsWord('FROM');
    var Starts: Boolean:= InFrom or FTokens[I].IsWord('JOIN') or FTokens[I].IsWord('INTO') or ((I = 0) and FTokens[I].IsWord('UPDATE'));
    if FTokens[I].IsWord('UPDATE') and TokenAt(FTokens, I + 1).IsWord('OR') then Starts:= False;
    if not Starts then
    begin
      Inc(I);
      Continue;
    end;
    Inc(I);
    if I > High(FTokens) then Break;
    I:= ReadTable(I);
    { FROM A, B }
    while InFrom and TokenAt(FTokens, I).IsSymbol(',') and (I < High(FTokens)) do I:= ReadTable(I + 1);
  end;
  { what stands in brackets behind FROM was skipped: its own tables }
  for var K: Integer:= 0 to High(FTokens) do
  begin
    if not (FTokens[K].IsWord('FROM') or FTokens[K].IsWord('JOIN')) or (K = High(FTokens)) then Continue;
    if (FScopes[K] <> NO_SCOPE) and IsNameToken(FTokens[K + 1]) and not FIsTableName[K + 1] then ReadTable(K + 1);
  end;
end;

function TStatementReader.NamesTable: Boolean;
begin
  for var Ref: TTableRef in FTables do
    if Ref.Name = FTable then Exit(True);
  Result:= False;
end;

{ The word of the table stands somewhere, or a part of the text is computed and may be it. }
function TStatementReader.NamedAnywhere: Boolean;
begin
  for var Token: TSqlToken in FTokens do
    if (SqlNameOf(Token) = FTable) or (Token.Kind = stkHole) or Token.IsSymbol('%') then Exit(True);
  Result:= False;
end;

{ A derived table, a procedure, or a name the program puts in. }
function TStatementReader.HasUnknownTable(pScope: Integer): Boolean;
begin
  for var Ref: TTableRef in FTables do
    if (Ref.Name = '') and (Ref.Scope = pScope) then Exit(True);
  Result:= False;
end;

function TStatementReader.ReadsTable(pScope: Integer): Boolean;
begin
  for var Ref: TTableRef in FTables do
    if (Ref.Name = FTable) and (Ref.Scope = pScope) then Exit(True);
  Result:= False;
end;

{ Whether the name at pIndex is the column of the table; pOther = it is the column of another one. }
function TStatementReader.IsSure(pIndex: Integer; out pOther: Boolean): Boolean;
var
  Ours, Others, Unknown: Boolean;
begin
  pOther:= False;
  if FIsDdl then
  begin
    { a CREATE or ALTER of other tables }
    pOther:= not NamedAnywhere;
    Exit(False);
  end;
  if not TokenAt(FTokens, pIndex - 1).IsSymbol('.') then
  begin
    Result:= ReadsTable(FScopes[pIndex]) and not HasUnknownTable(FScopes[pIndex]) and not FIsModule;
    { alone in a statement that never names the table and whose tables are all known }
    if not Result and not NamesTable and (FTables <> nil) then
    begin
      pOther:= True;
      for var Ref: TTableRef in FTables do
        if Ref.Name = '' then pOther:= False;
    end;
    Exit;
  end;
  var Before: string:= SqlNameOf(TokenAt(FTokens, pIndex - 2));
  Ours:= False;
  Others:= False;
  Unknown:= False;
  for var Ref: TTableRef in FTables do
    if (Ref.Alias = Before) or ((Ref.Alias = '') and (Ref.Name = Before)) then
    begin
      if Ref.Name = FTable then Ours:= True
      else if Ref.Name = '' then Unknown:= True
      else Others:= True;
    end;
  Result:= Ours and not Others and not Unknown and not FIsModule;
  pOther:= Others and not Ours and not Unknown;
end;

{ X in UPDATE .. SET X = and in the column list of an INSERT. }
function TStatementReader.IsWritten(pIndex: Integer): Boolean;
begin
  if not TokenAt(FTokens, pIndex + 1).IsSymbol('=') then Exit(False);
  var First: Integer:= if TokenAt(FTokens, pIndex - 1).IsSymbol('.') then pIndex - QUALIFIED_LENGTH else pIndex - 1;
  if not TokenAt(FTokens, First).IsSymbol(',') and not TokenAt(FTokens, First).IsWord('SET') then Exit(False);
  var Depth: Integer:= 0;
  for var I: Integer:= First downto 0 do
  begin
    if FTokens[I].IsSymbol(')') then Inc(Depth)
    else if FTokens[I].IsSymbol('(') then Dec(Depth);
    if Depth < 0 then Exit(False);
    if Depth > 0 then Continue;
    if FTokens[I].IsWord('SET') then Exit(True);
    if InWords(FTokens[I], FROM_ENDS) or FTokens[I].IsWord('SELECT') then Exit(False);
  end;
  Result:= False;
end;

procedure TStatementReader.Add(pUse: TSqlColumnUse; pSure: Boolean; pPos: Integer; pIsInsert: Boolean);
var
  Hit: TSqlColumnHit;
begin
  Hit.Use:= pUse;
  Hit.Sure:= pSure;
  Hit.Pos:= pPos;
  Hit.IsInsert:= pIsInsert;
  FHits:= FHits + [Hit];
end;

{ SELECT *, SELECT O.*, but not COUNT(*) and no product. }
procedure TStatementReader.ReadStars;
begin
  for var I: Integer:= 1 to High(FTokens) do
  begin
    if not FTokens[I].IsSymbol('*') then Continue;
    var Next: TSqlToken:= TokenAt(FTokens, I + 1);
    if not (Next.IsWord('FROM') or Next.IsSymbol(',')) then Continue;
    if FTokens[I - 1].IsSymbol('.') then
    begin
      var Before: string:= SqlNameOf(TokenAt(FTokens, I - 2));
      for var Ref: TTableRef in FTables do
        if (Ref.Name = FTable) and ((Ref.Alias = Before) or ((Ref.Alias = '') and (Ref.Name = Before))) then
        begin
          Add(scuAll, not FIsDdl, FTokens[I].Pos);
          Break;
        end;
    end
    else if ReadsTable(FScopes[I]) then
      Add(scuAll, not FIsDdl, FTokens[I].Pos);
  end;
end;

{ INSERT INTO <table>, UPDATE OR INSERT INTO <table>: what happens to the column. False = the statement is none of the table. }
function TStatementReader.ReadInsert: Boolean;
begin
  Result:= False;
  if FIsModule or FIsDdl then Exit;
  for var I: Integer:= 1 to High(FTokens) - 1 do
  begin
    if not (FTokens[I].IsWord('INTO') and FTokens[I - 1].IsWord('INSERT') and (SqlNameOf(FTokens[I + 1]) = FTable)) then Continue;
    Result:= True;
    var Open: Integer:= I + 2;
    if not TokenAt(FTokens, Open).IsSymbol('(') then
    begin
      Add(scuAll, True, FTokens[I + 1].Pos, True);
      Exit;
    end;
    var HasHole: Boolean:= False;
    var Last: Integer:= GroupEnd(FTokens, Open);
    for var K: Integer:= Open + 1 to Last - 1 do
    begin
      if K > High(FTokens) then Break;
      FIsTableName[K]:= True;
      if SqlNameOf(FTokens[K]) = FColumn then
      begin
        Add(scuWrites, True, FTokens[K].Pos);
        Exit;
      end;
      if (FTokens[K].Kind = stkHole) or FTokens[K].IsSymbol('%') then HasHole:= True;
    end;
    { a cut or computed list may hold it }
    Add(scuInsertWithout, not HasHole and (Last <= High(FTokens)), FTokens[I + 1].Pos);
    Exit;
  end;
end;

function TStatementReader.Read: TArray<TSqlColumnHit>;
begin
  FHits:= nil;
  if FTokens = nil then Exit(nil);
  FIsDdl:= InWords(FTokens[0], DDL_WORDS);
  FIsModule:= IsModuleHead(FTokens, 0);
  FindScopes;
  FindTables;
  ReadInsert;
  ReadStars;
  for var I: Integer:= 0 to High(FTokens) do
  begin
    if FIsTableName[I] or not IsNameToken(FTokens[I]) or (SqlNameOf(FTokens[I]) <> FColumn) then Continue;
    { X AS NAME: a name for the result only; NAME.X: the column is a table here }
    if TokenAt(FTokens, I - 1).IsWord('AS') or TokenAt(FTokens, I + 1).IsSymbol('.') or TokenAt(FTokens, I + 1).IsSymbol('(') then Continue;
    var Other: Boolean;
    var Sure: Boolean:= IsSure(I, Other);
    if Other then Continue;
    Add(if IsWritten(I) then scuWrites else scuReads, Sure, FTokens[I].Pos);
  end;
  Result:= FHits;
end;

function SqlColumnHits(const pSql, pTable, pColumn: string): TArray<TSqlColumnHit>;
begin
  Result:= nil;
  for var Statement: TSqlTokens in SplitSqlStatements(TokeniseSql(pSql)) do
  begin
    var Reader: TStatementReader:= TStatementReader.Create(Statement, pTable, pColumn);
    try
      for var Hit: TSqlColumnHit in Reader.Read do
      begin
        var Known: Integer:= -1;
        for var K: Integer:= 0 to High(Result) do
          if Result[K].Use = Hit.Use then Known:= K;
        if Known < 0 then
          Result:= Result + [Hit]
        else if Hit.Sure and not Result[Known].Sure then
          Result[Known]:= Hit;
      end;
    finally
      Reader.Free;
    end;
  end;
end;

end.
