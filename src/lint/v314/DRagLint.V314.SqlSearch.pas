unit DRagLint.V314.SqlSearch;

{ drag-lint 2.14, repository rules: what one SELECT, UPDATE or DELETE reads and by which columns -- its tables, the columns that join
  two of them, the columns it searches by, the column it sorts by. Tokens in, records out; which column belongs to which table is
  asked of the caller. What is not understood makes the query uncertain or the condition unread, it is never guessed. }

interface

uses
  System.SysUtils
  , DRagLint.V200.SqlShape
  ;

type
  /// <summary>Tells whether a table has a column.</summary>
  /// <param name="ATable">Upper-case table name.</param>
  /// <param name="AColumn">Upper-case column name.</param>
  /// <returns>True when it has.</returns>
  TSqlHasColumn = reference to function(const ATable, AColumn: string): Boolean;

  /// <summary>One table of a query.</summary>
  TSqlQueryTable = record
    /// <summary>Upper-case name; '' for a derived table, a procedure and a name of a WITH.</summary>
    Name: string;
    /// <summary>The name the query uses for it.</summary>
    Alias: string;
    /// <summary>True when the caller knows its columns.</summary>
    Known: Boolean;
  end;

  /// <summary>A column a query names.</summary>
  TSqlColumnUse = record
    /// <summary>Index of the table in the query.</summary>
    Table: Integer;
    /// <summary>Upper-case column name.</summary>
    Column: string;
    /// <summary>The first word of it, for the position.</summary>
    Token: TSqlToken;
  end;

  /// <summary>Two columns a query sets equal.</summary>
  TSqlJoin = record
    Left: TSqlColumnUse;
    Right: TSqlColumnUse;
  end;

  /// <summary>A column that has to equal one value.</summary>
  TSqlBound = record
    Column: TSqlColumnUse;
    /// <summary>The value as written.</summary>
    Value: string;
  end;

  /// <summary>One query.</summary>
  TSqlQuery = record
    Tables: TArray<TSqlQueryTable>;
    /// <summary>The conditions A.X = B.Y that always hold (not inside an OR).</summary>
    Joins: TArray<TSqlJoin>;
    /// <summary>The conditions A.X = value that always hold.</summary>
    Bounds: TArray<TSqlBound>;
    /// <summary>Per condition the columns it compares with a value in a way an index can serve. A condition with OR gives all of its
    /// columns in one entry, and none when one part of it is not read.</summary>
    Searches: TArray<TArray<TSqlColumnUse>>;
    /// <summary>The columns that stand in a condition in another way: in a function, with LIKE '%..', with IN (SELECT ..).</summary>
    Others: TArray<TSqlColumnUse>;
    /// <summary>The first column of ORDER BY; Table = -1 when there is none or it is not a plain column.</summary>
    Order: TSqlColumnUse;
    /// <summary>True when the query asks for its first rows only (FIRST, ROWS, FETCH, LIMIT).</summary>
    Limited: Boolean;
    /// <summary>True when it has a WHERE.</summary>
    HasWhere: Boolean;
    /// <summary>False when the program or a macro adds to the text, or a part of it has a form this unit does not know: there may be more
    /// conditions than the ones listed.</summary>
    Certain: Boolean;
  end;

/// <summary>The queries of one statement, sub-selects included.</summary>
/// <param name="ASql">The statement; a hole stands for a part the program computes.</param>
/// <param name="AHasColumn">Knows the columns.</param>
/// <param name="AKnowsTable">Knows the tables; gets an upper-case name.</param>
/// <returns>One per SELECT, and one for an UPDATE or a DELETE. A name of an outer query counts as a value in an inner one.</returns>
function SqlQueriesOf(const ASql: TSqlTokens; const AHasColumn: TSqlHasColumn; const AKnowsTable: TFunc<string, Boolean>): TArray<TSqlQuery>;

implementation

uses
  System.StrUtils
  , System.Math
  , DRagLint.V210.SqlScript
  ;

const
  NO_TABLE = -1;
  W_SELECT = 'SELECT';
  W_FROM = 'FROM';
  W_WHERE = 'WHERE';
  W_ORDER = 'ORDER';
  W_AND = 'AND';
  W_OR = 'OR';
  W_ON = 'ON';
  W_BETWEEN = 'BETWEEN';
  W_UNION = 'UNION';
  W_STARTING = 'STARTING';
  W_LIKE = 'LIKE';
  CLAUSE_ENDS: array[0..15] of string = (W_WHERE, 'GROUP', W_ORDER, 'HAVING', W_UNION, 'PLAN', 'ROWS', 'FETCH', 'OFFSET', 'LIMIT', 'FOR',
    'INTO', 'DO', 'WINDOW', 'RETURNING', 'OPTIMIZE');
  JOIN_WORDS: array[0..7] of string = ('JOIN', 'INNER', 'LEFT', 'RIGHT', 'FULL', 'OUTER', 'CROSS', 'NATURAL');
  FIRST_ROWS: array[0..3] of string = ('ROWS', 'FETCH', 'LIMIT', 'FIRST');
  COMPARISONS: array[0..4] of string = ('=', '<', '>', '<=', '>=');
  VALUE_WORDS: array[0..12] of string = ('NULL', 'TRUE', 'FALSE', 'CURRENT_DATE', 'CURRENT_TIME', 'CURRENT_TIMESTAMP', 'CURRENT_USER', 'LOCALTIME',
    'LOCALTIMESTAMP', 'DATE', 'TIME', 'TIMESTAMP', 'AS');
  { a condition with one of these is not split }
  CASE_WORD = 'CASE';
  { T . X }
  QUALIFIED_TOKENS = 3;
  { a pattern with a letter: 'x' }
  SHORTEST_PATTERN = 3;

type
  TRange = record
    First: Integer;
    Last: Integer;
  end;

  TRanges = TArray<TRange>;

  { What one comparison says. }
  TLeafKind = (lkOther, lkJoin, lkSearch);

  TLeaf = record
    Kind: TLeafKind;
    Column: TSqlColumnUse;
    Right: TSqlColumnUse;
    IsEqual: Boolean;
    Value: string;
  end;

  TQueryReader = record
  private
    FSql: TSqlTokens;
    FHas: TSqlHasColumn;
    FKnows: TFunc<string, Boolean>;
    FQuery: TSqlQuery;
    FAt: Integer;
    FSelects: Integer;
    function IsUnknownTable(AAt: Integer): Boolean;
    function IsClauseEnd(AAt: Integer): Boolean;
    function SkipUntil(AFrom: Integer; const AWords: array of string; AComma: Boolean): Integer;
    function ReadTable: Boolean;
    function ReadFrom: Boolean;
    procedure ReadOn;
    procedure ReadWhere;
    procedure ReadTail(AInUnion: Boolean);
    function Unwrap(const ARange: TRange): TRange;
    function Split(const ARange: TRange; const AWord: string): TRanges;
    procedure ReadCondition(const ARange: TRange);
    procedure ReadGroup(const AParts: TRanges);
    function ReadLeaf(const ARange: TRange): TLeaf;
    function OperatorAt(const ARange: TRange): Integer;
    function FindColumn(const AName: string): Integer;
    function ColumnAt(const ARange: TRange; out AUse: TSqlColumnUse): Boolean;
    function LocalNames(const ARange: TRange): TArray<TSqlColumnUse>;
    function IsValueAt(AAt: Integer): Boolean;
    function IsSearched(AAt: Integer; const AValue, ARight: TRange): Boolean;
    procedure CheckText(AFirst, ALast: Integer);
  public
    function RunSelect(ASelect: Integer; out AQuery: TSqlQuery): Boolean;
    function RunWrite(out AQuery: TSqlQuery): Boolean;
    procedure Prepare(const ASql: TSqlTokens; const AHasColumn: TSqlHasColumn; const AKnowsTable: TFunc<string, Boolean>);
  end;

function RangeOf(AFirst, ALast: Integer): TRange;
begin
  Result.First:= AFirst;
  Result.Last:= ALast;
end;

function NoColumn: TSqlColumnUse;
begin
  Result:= Default(TSqlColumnUse);
  Result.Table:= NO_TABLE;
end;

procedure TQueryReader.Prepare(const ASql: TSqlTokens; const AHasColumn: TSqlHasColumn; const AKnowsTable: TFunc<string, Boolean>);
begin
  FSql:= ASql;
  FHas:= AHasColumn;
  FKnows:= AKnowsTable;
  FSelects:= 0;
  for var LToken: TSqlToken in ASql do
  begin
    if LToken.IsWord(W_SELECT) then Inc(FSelects);
  end;
end;

{ T.X where no table of the query is called T: a table that has another name here, or none at all. An outer query can have a T. }
function TQueryReader.IsUnknownTable(AAt: Integer): Boolean;
begin
  if not IsNameToken(TokenAt(FSql, AAt)) or not TokenAt(FSql, AAt + 1).IsSymbol('.') or InWords(FSql[AAt], ['NEW', 'OLD']) then Exit(False);
  if TokenAt(FSql, AAt - 1).IsSymbol('.') then Exit(False);
  var LName: string:= SqlNameOf(FSql[AAt]).ToUpper;
  var LIsRenamed: Boolean:= False;
  for var LTable: TSqlQueryTable in FQuery.Tables do
  begin
    if LTable.Alias = LName then Exit(False);
    LIsRenamed:= LIsRenamed or (LTable.Name = LName);
  end;
  Result:= LIsRenamed or (FSelects <= 1);
end;

{ T.ORDER is a column. }
function TQueryReader.IsClauseEnd(AAt: Integer): Boolean;
begin
  if AAt >= Length(FSql) then Exit(True);
  var LToken: TSqlToken:= FSql[AAt];
  if LToken.IsSymbol(')') or LToken.IsSymbol(';') then Exit(True);
  Result:= InWords(LToken, CLAUSE_ENDS) and not TokenAt(FSql, AAt - 1).IsSymbol('.');
end;

{ The first token at this depth that ends the clause, is one of AWords or, with AComma, a comma. }
function TQueryReader.SkipUntil(AFrom: Integer; const AWords: array of string; AComma: Boolean): Integer;
begin
  Result:= AFrom;
  while not IsClauseEnd(Result) do
  begin
    if FSql[Result].IsSymbol('(') then Result:= Min(GroupEnd(FSql, Result) + 1, Length(FSql))
    else if AComma and FSql[Result].IsSymbol(',') then Exit
    else if InWords(FSql[Result], AWords) and not TokenAt(FSql, Result + 1).IsSymbol('(') then Exit
    else Inc(Result);
  end;
end;

{ What stands at AAt is a value: X = .., X LIKE .., X STARTING WITH .., X IN (.., F(..; not WHERE (.. }
function TQueryReader.IsValueAt(AAt: Integer): Boolean;
begin
  var LBefore: TSqlToken:= TokenAt(FSql, AAt - 1);
  var LFirst: TSqlToken:= TokenAt(FSql, AAt - 2);
  if LBefore.IsSymbol('(') then Exit(not (LFirst.IsSymbol('(') or InWords(LFirst, ['WHERE', 'ON', W_AND, 'OR', 'NOT'])));
  if LBefore.IsWord('WITH') then Exit(LFirst.IsWord(W_STARTING));
  Result:= MatchStr(LBefore.Text, COMPARISONS) or LBefore.IsSymbol(',') or InWords(LBefore, [W_LIKE, W_STARTING, W_BETWEEN]);
end;

{ A part the program computes, a macro, or a table nobody knows between two conditions. }
procedure TQueryReader.CheckText(AFirst, ALast: Integer);
begin
  for var I: Integer:= AFirst to ALast do
  begin
    var LToken: TSqlToken:= TokenAt(FSql, I);
    if LToken.IsSymbol('&') or LToken.IsSymbol('!') or IsUnknownTable(I) then FQuery.Certain:= False;
    if LToken.Kind <> stkHole then Continue;
    { a computed value: X = <hole>, IN (<hole>), and nothing but the next condition behind it }
    var LAfter: TSqlToken:= TokenAt(FSql, I + 1);
    var LEnds: Boolean:= (I = ALast) or LAfter.IsWord(W_AND) or LAfter.IsSymbol(')') or LAfter.IsSymbol(',');
    if not (IsValueAt(I) and LEnds) then FQuery.Certain:= False;
  end;
end;

function TQueryReader.ReadTable: Boolean;
begin
  var LTable: TSqlQueryTable:= Default(TSqlQueryTable);
  var LName: TSqlToken:= TokenAt(FSql, FAt);
  if LName.IsSymbol('(') then
  begin
    if not InWords(TokenAt(FSql, FAt + 1), [W_SELECT, 'WITH']) then Exit(False);
    FAt:= GroupEnd(FSql, FAt) + 1;
  end
  else
  begin
    if not IsNameToken(LName) or IsClauseEnd(FAt) then Exit(False);
    LTable.Name:= SqlNameOf(LName).ToUpper;
    LTable.Alias:= LTable.Name;
    Inc(FAt);
    if TokenAt(FSql, FAt).IsSymbol('.') then Exit(False);
    if TokenAt(FSql, FAt).IsSymbol('(') then
    begin
      LTable.Name:= '';
      FAt:= GroupEnd(FSql, FAt) + 1;
    end;
  end;
  if TokenAt(FSql, FAt).IsWord('AS') then Inc(FAt);
  LName:= TokenAt(FSql, FAt);
  if IsNameToken(LName) and not (IsClauseEnd(FAt) or InWords(LName, JOIN_WORDS) or InWords(LName, [W_ON, 'USING', 'SET', 'WITH'])) then
  begin
    LTable.Alias:= SqlNameOf(LName).ToUpper;
    Inc(FAt);
  end;
  LTable.Known:= (LTable.Name <> '') and FKnows(LTable.Name);
  FQuery.Tables:= FQuery.Tables + [LTable];
  Result:= True;
end;

procedure TQueryReader.ReadOn;
begin
  var LFirst: Integer:= FAt + 1;
  { a comma and a JOIN end an ON; LEFT( and RIGHT( are functions }
  FAt:= SkipUntil(LFirst, ['JOIN', 'INNER', 'LEFT', 'RIGHT', 'FULL', 'CROSS', 'NATURAL', W_ON], True);
  CheckText(LFirst, FAt - 1);
  ReadCondition(RangeOf(LFirst, FAt - 1));
end;

{ The ON conditions name tables that come later, so they are read when all tables are. }
function TQueryReader.ReadFrom: Boolean;
begin
  Result:= ReadTable;
  var LOns: TArray<Integer>:= nil;
  while Result and not IsClauseEnd(FAt) do
  begin
    var LToken: TSqlToken:= FSql[FAt];
    if LToken.IsSymbol(',') then
    begin
      Inc(FAt);
      Result:= ReadTable;
    end
    else if InWords(LToken, JOIN_WORDS) then
    begin
      while InWords(TokenAt(FSql, FAt), JOIN_WORDS) do
      begin
        if FSql[FAt].IsWord('NATURAL') then Exit(False);
        Inc(FAt);
      end;
      Result:= ReadTable;
    end
    else if LToken.IsWord(W_ON) then
    begin
      LOns:= LOns + [FAt];
      FAt:= SkipUntil(FAt + 1, ['JOIN', 'INNER', 'LEFT', 'RIGHT', 'FULL', 'CROSS', 'NATURAL', W_ON], True);
    end
    else Exit(False);  // USING, WITH LOCK, a hole
  end;
  if not Result then Exit;
  var LEnd: Integer:= FAt;
  for var LOn: Integer in LOns do
  begin
    FAt:= LOn;
    ReadOn;
  end;
  FAt:= LEnd;
end;

procedure TQueryReader.ReadWhere;
begin
  if not TokenAt(FSql, FAt).IsWord(W_WHERE) then Exit;
  FQuery.HasWhere:= True;
  var LFirst: Integer:= FAt + 1;
  FAt:= SkipUntil(LFirst, [], False);
  CheckText(LFirst, FAt - 1);
  ReadCondition(RangeOf(LFirst, FAt - 1));
end;

{ GROUP BY .. ORDER BY .. ROWS .. }
procedure TQueryReader.ReadTail(AInUnion: Boolean);
begin
  var LGrouped: Boolean:= AInUnion;
  while (FAt < Length(FSql)) and not (FSql[FAt].IsSymbol(')') or FSql[FAt].IsSymbol(';')) do
  begin
    var LToken: TSqlToken:= FSql[FAt];
    if InWords(LToken, ['INTO', 'DO']) then Exit;  // FOR SELECT .. INTO .. DO: other statements follow
    if InWords(LToken, ['GROUP', W_UNION]) then LGrouped:= True
    else if InWords(LToken, FIRST_ROWS) then FQuery.Limited:= True
    else if LToken.IsWord(W_ORDER) and TokenAt(FSql, FAt + 1).IsWord('BY') and not LGrouped then
    begin
      var LFirst: Integer:= FAt + 2;
      var LEnd: Integer:= SkipUntil(LFirst, ['ASC', 'ASCENDING', 'DESC', 'DESCENDING', 'NULLS', 'COLLATE'], True);
      if not ColumnAt(RangeOf(LFirst, LEnd - 1), FQuery.Order) then FQuery.Order:= NoColumn;
    end;
    FAt:= if LToken.IsSymbol('(') then GroupEnd(FSql, FAt) + 1 else FAt + 1;
  end;
end;

{ Without the brackets around the whole. }
function TQueryReader.Unwrap(const ARange: TRange): TRange;
begin
  Result:= ARange;
  while (Result.First < Result.Last) and FSql[Result.First].IsSymbol('(') and (GroupEnd(FSql, Result.First) = Result.Last)
    and not FSql[Result.First + 1].IsWord(W_SELECT) do
  begin
    Inc(Result.First);
    Dec(Result.Last);
  end;
end;

{ The parts between AWord at this depth; the AND of a BETWEEN is none. }
function TQueryReader.Split(const ARange: TRange; const AWord: string): TRanges;
begin
  Result:= nil;
  var LStart: Integer:= ARange.First;
  var LBetween: Boolean:= False;
  var I: Integer:= ARange.First;
  while I <= ARange.Last do
  begin
    if FSql[I].IsSymbol('(') then I:= GroupEnd(FSql, I)
    else if FSql[I].IsWord(CASE_WORD) then Exit(TRanges.Create(ARange))
    else if FSql[I].IsWord(W_BETWEEN) then LBetween:= True
    else if LBetween and FSql[I].IsWord(W_AND) then LBetween:= False
    else if FSql[I].IsWord(AWord) then
    begin
      Result:= Result + [RangeOf(LStart, I - 1)];
      LStart:= I + 1;
    end;
    Inc(I);
  end;
  Result:= Result + [RangeOf(LStart, ARange.Last)];
end;

{ OR binds weaker than AND. }
procedure TQueryReader.ReadCondition(const ARange: TRange);
begin
  var LRange: TRange:= Unwrap(ARange);
  if LRange.First > LRange.Last then Exit;
  var LParts: TRanges:= Split(LRange, W_OR);
  if Length(LParts) > 1 then
  begin
    ReadGroup(LParts);
    Exit;
  end;
  LParts:= Split(LRange, W_AND);
  if Length(LParts) > 1 then
  begin
    for var LPart: TRange in LParts do ReadCondition(LPart);
    Exit;
  end;
  var LLeaf: TLeaf:= ReadLeaf(LRange);
  case LLeaf.Kind of
    lkJoin:
      begin
        var LJoin: TSqlJoin;
        LJoin.Left:= LLeaf.Column;
        LJoin.Right:= LLeaf.Right;
        FQuery.Joins:= FQuery.Joins + [LJoin];
      end;
    lkSearch:
      begin
        FQuery.Searches:= FQuery.Searches + [TArray<TSqlColumnUse>.Create(LLeaf.Column)];
        if LLeaf.IsEqual then
        begin
          var LBound: TSqlBound;
          LBound.Column:= LLeaf.Column;
          LBound.Value:= LLeaf.Value;
          FQuery.Bounds:= FQuery.Bounds + [LBound];
        end;
      end;
  else
    FQuery.Others:= FQuery.Others + LocalNames(LRange);
  end;
end;

{ A OR B: an index serves it when it serves every part. }
procedure TQueryReader.ReadGroup(const AParts: TRanges);
begin
  var LColumns: TArray<TSqlColumnUse>:= nil;
  var LAll: Boolean:= True;
  for var LPart: TRange in AParts do
  begin
    var LRange: TRange:= Unwrap(LPart);
    if LRange.First > LRange.Last then Continue;
    var LLeaf: TLeaf:= Default(TLeaf);
    if (Length(Split(LRange, W_AND)) = 1) and (Length(Split(LRange, W_OR)) = 1) then LLeaf:= ReadLeaf(LRange);
    if LLeaf.Kind = lkSearch then LColumns:= LColumns + [LLeaf.Column]
    else
    begin
      LAll:= False;
      FQuery.Others:= FQuery.Others + LocalNames(LRange);
    end;
  end;
  if LAll then FQuery.Searches:= FQuery.Searches + [LColumns]
  else FQuery.Others:= FQuery.Others + LColumns;
end;

{ The comparison of a condition that holds one; -1 when it has none this unit reads. }
function TQueryReader.OperatorAt(const ARange: TRange): Integer;
begin
  Result:= ARange.First;
  while Result <= ARange.Last do
  begin
    var LToken: TSqlToken:= FSql[Result];
    if InWords(LToken, ['NOT', 'EXISTS']) then Exit(-1);
    if LToken.IsSymbol('(') then Result:= GroupEnd(FSql, Result)
    else if (LToken.Kind = stkSymbol) and MatchStr(LToken.Text, COMPARISONS) then Exit
    else if InWords(LToken, ['IN', W_BETWEEN, W_LIKE, W_STARTING, 'IS']) then Exit;
    Inc(Result);
  end;
  Result:= -1;
end;

{ The one table of the query that has the column; -1 when none or several have it, or when a table is there whose columns are not known. }
function TQueryReader.FindColumn(const AName: string): Integer;
begin
  Result:= NO_TABLE;
  for var I: Integer:= 0 to High(FQuery.Tables) do
  begin
    if not FQuery.Tables[I].Known then Exit(NO_TABLE);
    if not FHas(FQuery.Tables[I].Name, AName) then Continue;
    if Result <> NO_TABLE then Exit(NO_TABLE);
    Result:= I;
  end;
end;

{ X or T.X of a table of this query, and nothing else. }
function TQueryReader.ColumnAt(const ARange: TRange; out AUse: TSqlColumnUse): Boolean;
begin
  AUse:= NoColumn;
  var LRange: TRange:= Unwrap(ARange);
  var LCount: Integer:= LRange.Last - LRange.First + 1;
  if (LCount < 1) or not IsNameToken(FSql[LRange.First]) or InWords(FSql[LRange.First], VALUE_WORDS) then Exit(False);
  AUse.Token:= FSql[LRange.First];
  AUse.Column:= SqlNameOf(FSql[LRange.Last]).ToUpper;
  if LCount = 1 then AUse.Table:= FindColumn(AUse.Column)
  else if (LCount = QUALIFIED_TOKENS) and FSql[LRange.First + 1].IsSymbol('.') then
  begin
    var LAlias: string:= SqlNameOf(AUse.Token).ToUpper;
    for var I: Integer:= 0 to High(FQuery.Tables) do
    begin
      if FQuery.Tables[I].Alias = LAlias then AUse.Table:= I;
    end;
  end;
  if AUse.Table = NO_TABLE then Exit(False);
  Result:= FQuery.Tables[AUse.Table].Known and FHas(FQuery.Tables[AUse.Table].Name, AUse.Column);
end;

{ Every column of this query's tables in a piece of text. }
function TQueryReader.LocalNames(const ARange: TRange): TArray<TSqlColumnUse>;
begin
  Result:= nil;
  var I: Integer:= ARange.First;
  while I <= ARange.Last do
  begin
    var LLast: Integer:= if TokenAt(FSql, I + 1).IsSymbol('.') then I + 2 else I;
    var LUse: TSqlColumnUse;
    if IsNameToken(FSql[I]) and (LLast <= ARange.Last) and not TokenAt(FSql, LLast + 1).IsSymbol('(') and ColumnAt(RangeOf(I, LLast), LUse) then
      Result:= Result + [LUse];
    I:= LLast + 1;
  end;
end;

{ The condition with the operator at AAt looks for rows by a value an index can find. }
function TQueryReader.IsSearched(AAt: Integer; const AValue, ARight: TRange): Boolean;
begin
  { a value made of this query's own columns is none, and neither is the list of IN (SELECT ..) }
  if Length(LocalNames(AValue)) > 0 then Exit(False);
  if FSql[AAt].IsWord('IN') then Exit(not TokenAt(FSql, AAt + 2).IsWord(W_SELECT));
  { IS NULL and IS NOT DISTINCT FROM; not IS NOT NULL and IS DISTINCT FROM }
  if FSql[AAt].IsWord('IS') then Exit(InWords(FSql[AValue.First], ['NULL', 'TRUE', 'FALSE']) or TokenAt(FSql, AAt + 2).IsWord('DISTINCT'));
  if not FSql[AAt].IsWord(W_LIKE) then Exit(True);
  var LPattern: TSqlToken:= FSql[ARight.First];
  Result:= (LPattern.Kind = stkString) and (Length(LPattern.Text) >= SHORTEST_PATTERN) and not CharInSet(LPattern.Text[2], ['%', '_', SQL_HOLE]);
end;

function TQueryReader.ReadLeaf(const ARange: TRange): TLeaf;
begin
  Result:= Default(TLeaf);
  var LAt: Integer:= OperatorAt(ARange);
  if LAt <= ARange.First then Exit;
  var LOperator: TSqlToken:= FSql[LAt];
  var LLeft: TRange:= RangeOf(ARange.First, LAt - 1);
  var LRight: TRange:= RangeOf(LAt + 1, ARange.Last);
  if LRight.First > LRight.Last then Exit;
  var LSwapped: Boolean:= False;
  if not ColumnAt(LLeft, Result.Column) then
  begin
    { :P = X }
    LSwapped:= (LOperator.Kind = stkSymbol) and ColumnAt(LRight, Result.Column) and (Length(LocalNames(LLeft)) = 0);
    if not LSwapped then Exit;
  end;
  Result.IsEqual:= LOperator.IsSymbol('=');
  if not LSwapped and ColumnAt(LRight, Result.Right) then
  begin
    if Result.IsEqual and (Result.Right.Table <> Result.Column.Table) then Result.Kind:= lkJoin;
    Exit;
  end;
  var LValue: TRange:= if LSwapped then LLeft else LRight;
  if not IsSearched(LAt, LValue, LRight) then Exit;
  for var I: Integer:= LValue.First to LValue.Last do
  begin
    Result.Value:= Result.Value + FSql[I].Text + ' ';
  end;
  Result.Kind:= lkSearch;
end;

function TQueryReader.RunSelect(ASelect: Integer; out AQuery: TSqlQuery): Boolean;
begin
  FQuery:= Default(TSqlQuery);
  FQuery.Certain:= True;
  FQuery.Order:= NoColumn;
  FQuery.Limited:= TokenAt(FSql, ASelect + 1).IsWord('FIRST');
  FAt:= ASelect + 1;
  while (FAt < Length(FSql)) and not FSql[FAt].IsWord(W_FROM) do
  begin
    if FSql[FAt].IsSymbol(')') or FSql[FAt].IsSymbol(';') then Exit(False);
    FAt:= if FSql[FAt].IsSymbol('(') then GroupEnd(FSql, FAt) + 1 else FAt + 1;
  end;
  Inc(FAt);
  if (FAt >= Length(FSql)) or not ReadFrom then Exit(False);
  ReadWhere;
  var LBefore: TSqlToken:= TokenAt(FSql, ASelect - 1);
  ReadTail(LBefore.IsWord(W_UNION) or LBefore.IsWord('ALL') or TokenAt(FSql, ASelect + 1).IsWord('DISTINCT'));
  AQuery:= FQuery;
  Result:= True;
end;

{ UPDATE T SET .. WHERE, DELETE FROM T WHERE }
function TQueryReader.RunWrite(out AQuery: TSqlQuery): Boolean;
begin
  if not InWords(TokenAt(FSql, 0), ['UPDATE', 'DELETE']) then Exit(False);
  FQuery:= Default(TSqlQuery);
  FQuery.Certain:= True;
  FQuery.Order:= NoColumn;
  FAt:= if FSql[0].IsWord('DELETE') then 2 else 1;
  if not ReadTable then Exit(False);
  while (FAt < Length(FSql)) and not FSql[FAt].IsWord(W_WHERE) do
    FAt:= if FSql[FAt].IsSymbol('(') then GroupEnd(FSql, FAt) + 1 else FAt + 1;
  ReadWhere;
  AQuery:= FQuery;
  Result:= True;
end;

function SqlQueriesOf(const ASql: TSqlTokens; const AHasColumn: TSqlHasColumn; const AKnowsTable: TFunc<string, Boolean>): TArray<TSqlQuery>;
begin
  Result:= nil;
  var LReader: TQueryReader:= Default(TQueryReader);
  LReader.Prepare(ASql, AHasColumn, AKnowsTable);
  var LQuery: TSqlQuery;
  if LReader.RunWrite(LQuery) then Result:= [LQuery];
  for var I: Integer:= 0 to High(ASql) do
  begin
    if ASql[I].IsWord(W_SELECT) and LReader.RunSelect(I, LQuery) then Result:= Result + [LQuery];
  end;
end;

end.