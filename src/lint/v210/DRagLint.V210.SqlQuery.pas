unit DRagLint.V210.SqlQuery;

{ 2.1 lane RULESCHEMA -- the checks on one SQL statement that reads data:
    sql-random-order            -- ORDER BY RAND()
    sql-join-without-condition  -- FROM A, B with nothing that joins the two
    sql-list-in-column          -- LIKE '%,' || X || ',%': the column holds a list
  The join check needs qualified names to know which table a condition speaks of; an unqualified name or a computed part
  could join anything, so the query is left alone. }

interface

uses
  DRagLint.V200.SqlShape
  , DRagLint.V210.SqlScript
  ;

const
  /// <summary>ORDER BY of a random value.</summary>
  RULE_SQL_RANDOM = 'sql-random-order';
  /// <summary>Two tables of one FROM that no condition joins.</summary>
  RULE_SQL_JOIN = 'sql-join-without-condition';
  /// <summary>A column that holds a list of values.</summary>
  RULE_SQL_LIST = 'sql-list-in-column';

/// <summary>ORDER BY RAND() and its relatives in one statement.</summary>
/// <param name="ASql">The statement.</param>
/// <returns>The hits; nil when none.</returns>
function FindRandomOrder(const ASql: TSqlTokens): TArray<TSqlHit>;

/// <summary>The queries of a statement whose FROM lists two tables that no condition joins.</summary>
/// <param name="ASql">The statement.</param>
/// <param name="AComplete">False when the program may still add to the text: a query that runs to the end of the text is
/// then left alone.</param>
/// <returns>At most one hit per query; nil when none.</returns>
/// <remarks>
/// Silent for CROSS JOIN, a table limited by = or IN, a derived table, a selectable procedure and a one-row system table.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V210.SchemaRules.TFileTexts.Check (DRagLint.V210.SchemaRules.pas)</para>
/// <para>Calls: Default, DRagLint.V200.SqlShape.TSqlToken.IsWord, DRagLint.V210.SqlQuery.TQueryReader.Run, DRagLint.V210.SqlScript.SqlHit, System.SysUtils.Format/2</para>
/// <seealso cref="DRagLint.V200.SqlShape.TSqlToken.IsWord"/>
/// <seealso cref="DRagLint.V210.SqlQuery.TQueryReader.Run"/>
/// <seealso cref="DRagLint.V210.SqlScript.SqlHit"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FindUnjoinedTables(const ASql: TSqlTokens; AComplete: Boolean): TArray<TSqlHit>;

/// <summary>A search for one item inside a delimited list that a column holds.</summary>
/// <param name="ASql">The statement.</param>
/// <returns>The hits; nil when none.</returns>
function FindListSearches(const ASql: TSqlTokens): TArray<TSqlHit>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  ;

const
  MSG_RANDOM = 'ORDER BY %s() gives every row a random value and sorts them all: slow on a large table -- pick random keys instead.';
  MSG_JOIN = 'FROM lists %s and %s with no condition between them: every row of one is paired with every row of the other -- add the join condition or write CROSS JOIN.';
  MSG_LIST = 'The search for %s inside a delimited text means the column holds a list: no index or foreign key can work on it -- use a table with one row per value.';

  RANDOM_CALLS: array[0..5] of string = ('RAND', 'RANDOM', 'NEWID', 'GEN_UUID', 'UUID', 'DBMS_RANDOM');
  CLAUSE_ENDS: array[0..15] of string = ('WHERE', 'GROUP', 'ORDER', 'HAVING', 'UNION', 'PLAN', 'ROWS', 'FETCH', 'OFFSET', 'LIMIT', 'FOR',
    'INTO', 'DO', 'WITH', 'WINDOW', 'RETURNING');
  JOIN_WORDS: array[0..7] of string = ('JOIN', 'INNER', 'LEFT', 'RIGHT', 'FULL', 'OUTER', 'CROSS', 'NATURAL');
  { Words of a condition that are not column names. A word that is missing here only makes the rule silent. }
  CONDITION_KEYWORDS: array[0..33] of string = ('AND', 'OR', 'NOT', 'IN', 'IS', 'NULL', 'LIKE', 'BETWEEN', 'EXISTS', 'CONTAINING', 'STARTING',
    'WITH', 'SIMILAR', 'TO', 'ESCAPE', 'ANY', 'ALL', 'SOME', 'DISTINCT', 'FROM', 'TRUE', 'FALSE', 'UNKNOWN', 'CURRENT_DATE', 'CURRENT_TIME',
    'CURRENT_TIMESTAMP', 'CURRENT_USER', 'CASE', 'WHEN', 'THEN', 'ELSE', 'END', 'AS', 'CAST');
  ITEM_AFTER_LIKE = 3;  // LIKE '%,' || <3>
  ONE_ROW_TABLES: array[0..2] of string = ('RDB$DATABASE', 'MON$DATABASE', 'DUAL');
  LIST_MARK = '^''(%[,;|]|[,;|]%?)''$';   // the text before or after the item: '%,'  ',%'  ','
  LIST_CONSTANT = '^''%([,;|]).*\1%''$';  // the whole pattern as one text: '%,5,%'

type
  TFromItem = record
    Name : TSqlToken;
    Alias: string;
    Bound: Boolean;  // at most a few rows as far as the text tells
    Group: Integer;  // items joined to each other have the same number
  end;

  TRange = record
    First: Integer;
    Last : Integer;
  end;

  { One SELECT of a statement. }
  TQueryReader = record
  private
    FSql  : TSqlTokens;
    FItems: TArray<TFromItem>;
    FConds: TArray<TRange>;
    FCtes : TArray<string>;
    FAt   : Integer;
    function IsClauseEnd(AAt: Integer): Boolean;
    function SkipUntil(AFrom: Integer; const AWords: array of string; AComma: Boolean): Integer;
    function ReadItem(ANewGroup: Boolean): Boolean;
    function ReadFrom: Boolean;
    procedure ReadConditions;
    procedure AddConds(AFirst, ALast: Integer);
    procedure Join(AOld, ANew: Integer);
    function ItemOf(const AAlias: string): Integer;
    function IsLocal(AAt: Integer): Boolean;
    function Limits(AAt: Integer): Boolean;
    function Apply(const ACond: TRange): Boolean;
  public
    function Run(const ASql: TSqlTokens; ASelect: Integer; AComplete: Boolean; out AFirst, ASecond: TSqlToken): Boolean;
  end;

{ ---- sql-random-order ---- }

function FindRandomOrder(const ASql: TSqlTokens): TArray<TSqlHit>;
begin
  Result:= nil;
  for var I: Integer:= 1 to High(ASql) do
  begin
    if not (ASql[I].IsWord('BY') and ASql[I - 1].IsWord('ORDER')) then Continue;
    var At: Integer:= I + 1;
    while At < Length(ASql) do
    begin
      if InWords(ASql[At], RANDOM_CALLS) and (TokenAt(ASql, At + 1).IsSymbol('(') or TokenAt(ASql, At + 1).IsSymbol('.')) then
        Result:= Result + [SqlHit(RULE_SQL_RANDOM, ASql[At], Format(MSG_RANDOM, [UpperCase(ASql[At].Text)]))];
      { the next sort item }
      while (At < Length(ASql)) and (not ASql[At].IsSymbol(',')) and (not ASql[At].IsSymbol(')')) do
        At:= if ASql[At].IsSymbol('(') then GroupEnd(ASql, At) + 1 else At + 1;
      if TokenAt(ASql, At).IsSymbol(')') then Break;
      Inc(At);
    end;
  end;
end;

{ ---- sql-list-in-column ---- }

function FindListSearches(const ASql: TSqlTokens): TArray<TSqlHit>;
begin
  Result:= nil;
  var ListRx: TRegEx:= TRegEx.Create(LIST_CONSTANT);
  for var I: Integer:= 0 to High(ASql) do
  begin
    if not InWords(ASql[I], ['LIKE', 'CONTAINING']) then Continue;
    var Left: TSqlToken:= TokenAt(ASql, I + 1);
    if Left.Kind <> stkString then Continue;
    if ListRx.IsMatch(Left.Text) then
    begin
      Result:= Result + [SqlHit(RULE_SQL_LIST, Left, Format(MSG_LIST, [Left.Text]))];
      Continue;
    end;
    { '%,' || X || ',%' }
    var Item : TSqlToken:= TokenAt(ASql, I + ITEM_AFTER_LIKE);
    var Right: Integer:= I + ITEM_AFTER_LIKE + 1;
    if TokenAt(ASql, Right).IsSymbol('(') then Right:= GroupEnd(ASql, Right) + 1;
    while TokenAt(ASql, Right).IsSymbol('.') do Inc(Right, 2);
    if TRegEx.IsMatch(Left.Text, LIST_MARK) and TokenAt(ASql, I + 2).IsSymbol('||') and TokenAt(ASql, Right).IsSymbol('||')
      and TRegEx.IsMatch(TokenAt(ASql, Right + 1).Text, LIST_MARK) then
      Result:= Result + [SqlHit(RULE_SQL_LIST, Left, Format(MSG_LIST, [if Item.Kind = stkHole then 'a value' else Item.Text]))];
  end;
end;

{ ---- sql-join-without-condition ---- }

{ The names of WITH N AS (..) and WITH N (A, B) AS (..). }
function CteNames(const ASql: TSqlTokens): TArray<string>;
begin
  Result:= nil;
  for var I: Integer:= 1 to High(ASql) - 1 do
    if ASql[I].IsWord('AS') and ASql[I + 1].IsSymbol('(') then
    begin
      var At: Integer:= I - 1;
      if ASql[At].IsSymbol(')') then
        while (At > 0) and (not ASql[At + 1].IsSymbol('(')) do Dec(At);
      if IsNameToken(ASql[At]) then Result:= Result + [SqlNameOf(ASql[At])];
    end;
end;

function TQueryReader.IsClauseEnd(AAt: Integer): Boolean;
begin
  var T: TSqlToken:= TokenAt(FSql, AAt);
  if (AAt >= Length(FSql)) or T.IsSymbol(')') or T.IsSymbol(';') then Exit(True);
  { T.ORDER is a column, STARTING WITH a comparison }
  Result:= InWords(T, CLAUSE_ENDS) and (not TokenAt(FSql, AAt - 1).IsSymbol('.')) and (not TokenAt(FSql, AAt - 1).IsWord('STARTING'));
end;

{ The first token at this depth that ends the clause, is one of AWords or, with AComma, a comma. }
function TQueryReader.SkipUntil(AFrom: Integer; const AWords: array of string; AComma: Boolean): Integer;
begin
  Result:= AFrom;
  while not IsClauseEnd(Result) do
    if FSql[Result].IsSymbol('(') then Result:= GroupEnd(FSql, Result) + 1
    else if (AComma and FSql[Result].IsSymbol(',')) or (InWords(FSql[Result], AWords) and (not TokenAt(FSql, Result + 1).IsSymbol('('))) then Exit
    else Inc(Result);
end;

procedure TQueryReader.Join(AOld, ANew: Integer);
begin
  for var I: Integer:= 0 to High(FItems) do
    if FItems[I].Group = AOld then FItems[I].Group:= ANew;
end;

function TQueryReader.ItemOf(const AAlias: string): Integer;
begin
  for Result:= 0 to High(FItems) do
    if SameText(FItems[Result].Alias, AAlias) then Exit;
  Result:= -1;
end;

{ One table of the FROM list. False: a form this reader does not know. }
function TQueryReader.ReadItem(ANewGroup: Boolean): Boolean;
begin
  var Item: TFromItem:= Default(TFromItem);
  Item.Name := TokenAt(FSql, FAt);
  Item.Group:= if ANewGroup or (Length(FItems) = 0) then Length(FItems) else FItems[High(FItems)].Group;
  if Item.Name.IsSymbol('(') then
  begin
    if not InWords(TokenAt(FSql, FAt + 1), ['SELECT', 'WITH']) then Exit(False);
    Item.Bound:= True;
    FAt:= GroupEnd(FSql, FAt) + 1;
  end
  else
  begin
    if not IsNameToken(Item.Name) or IsClauseEnd(FAt) then Exit(False);
    while TokenAt(FSql, FAt + 1).IsSymbol('.') do Inc(FAt, 2);
    Item.Name := TokenAt(FSql, FAt);
    Item.Alias:= SqlNameOf(Item.Name);
    Item.Bound:= MatchText(Item.Alias, ONE_ROW_TABLES) or MatchText(Item.Alias, FCtes);
    Inc(FAt);
    if TokenAt(FSql, FAt).IsSymbol('(') then
    begin
      Item.Bound:= True;
      FAt:= GroupEnd(FSql, FAt) + 1;
    end;
  end;
  if TokenAt(FSql, FAt).IsWord('AS') then Inc(FAt);
  if IsNameToken(TokenAt(FSql, FAt)) and (not IsClauseEnd(FAt)) and (not InWords(TokenAt(FSql, FAt), JOIN_WORDS))
    and (not InWords(TokenAt(FSql, FAt), ['ON', 'USING'])) then
  begin
    Item.Alias:= SqlNameOf(FSql[FAt]);
    Inc(FAt);
  end;
  FItems:= FItems + [Item];
  Result:= True;
end;

{ FROM A, B JOIN C ON ..: the items, and the ON conditions into FConds. }
function TQueryReader.ReadFrom: Boolean;
begin
  if not ReadItem(True) then Exit(False);
  while not IsClauseEnd(FAt) do
  begin
    var T: TSqlToken:= FSql[FAt];
    if T.IsSymbol(',') then
    begin
      Inc(FAt);
      if not ReadItem(True) then Exit(False);
    end
    else if InWords(T, JOIN_WORDS) then
    begin
      { CROSS and NATURAL say what they mean }
      var Free: Boolean:= False;
      while InWords(TokenAt(FSql, FAt), JOIN_WORDS) do
      begin
        Free:= Free or InWords(FSql[FAt], ['CROSS', 'NATURAL']);
        Inc(FAt);
      end;
      if not ReadItem(not Free) then Exit(False);
      { JOIN without ON: the condition is missing from the text, not from the query }
      if not (Free or InWords(TokenAt(FSql, FAt), JOIN_WORDS) or TokenAt(FSql, FAt).IsWord('ON')) then Exit(False);
    end
    else if T.IsWord('ON') then
    begin
      var First: Integer:= FAt + 1;
      FAt:= SkipUntil(First, ['JOIN', 'INNER', 'LEFT', 'RIGHT', 'FULL', 'CROSS', 'NATURAL', 'ON'], True);
      AddConds(First, FAt - 1);
    end
    else Exit(False);  // USING, table hints, anything else
  end;
  Result:= True;
end;

{ The parts between the ANDs. }
procedure TQueryReader.AddConds(AFirst, ALast: Integer);
var
  Part: TRange;
begin
  Part.First:= AFirst;
  while Part.First <= ALast do
  begin
    Part.Last:= SkipUntil(Part.First, ['AND'], False) - 1;
    if Part.Last > ALast then Part.Last:= ALast;
    FConds:= FConds + [Part];
    Part.First:= Part.Last + 2;
  end;
end;

procedure TQueryReader.ReadConditions;
begin
  if not TokenAt(FSql, FAt).IsWord('WHERE') then Exit;
  var First: Integer:= FAt + 1;
  FAt:= SkipUntil(First, [], False);
  AddConds(First, FAt - 1);
end;

{ A column of one of the tables: the name at AAt or the one that ends there. }
function TQueryReader.IsLocal(AAt: Integer): Boolean;
begin
  Result:= (TokenAt(FSql, AAt + 1).IsSymbol('.') and (ItemOf(SqlNameOf(TokenAt(FSql, AAt))) >= 0))
    or (TokenAt(FSql, AAt - 1).IsSymbol('.') and (ItemOf(SqlNameOf(TokenAt(FSql, AAt - 2))) >= 0));
end;

{ IN, and = with a value or an outer column on one side: few rows are left. A.X = A.Y limits nothing that is known. }
function TQueryReader.Limits(AAt: Integer): Boolean;
begin
  Result:= FSql[AAt].IsWord('IN') or (FSql[AAt].IsSymbol('=') and not (IsLocal(AAt - 1) and IsLocal(AAt + 1)));
end;

{ Joins the tables one condition names. False: it holds a name that could belong to any table. }
function TQueryReader.Apply(const ACond: TRange): Boolean;
begin
  var Only : Integer:= -1;  // dl:ok index-possibly-out-of-range@eba8 -- RULESCHEMA: Only comes from ItemOf and is tested against -1 first
  var Binds: Boolean:= False;
  var Names: Integer:= 0;
  var Several: Boolean:= False;
  var I: Integer:= ACond.First;
  while I <= ACond.Last do
  begin
    var T: TSqlToken:= FSql[I];
    Binds:= Binds or Limits(I);
    if T.Kind = stkHole then Exit(False);
    if IsNameToken(T) and (not InWords(T, CONDITION_KEYWORDS)) and (not TokenAt(FSql, I + 1).IsSymbol('(')) then
    begin
      if not TokenAt(FSql, I + 1).IsSymbol('.') then Exit(False);
      Inc(Names);
      var Item: Integer:= ItemOf(SqlNameOf(T));
      while TokenAt(FSql, I + 1).IsSymbol('.') do Inc(I, 2);
      if Item >= 0 then
      begin
        if Only >= 0 then Join(FItems[Item].Group, FItems[Only].Group);
        Several:= Several or ((Only >= 0) and (Only <> Item));
        Only:= Item;  // dl:ok index-possibly-out-of-range@f1df -- RULESCHEMA: Only comes from ItemOf and is tested against -1 first
      end;
    end;
    Inc(I);
  end;
  if Binds and (Only >= 0) and (not Several) then FItems[Only].Bound:= True;
  { ON 1 = 1 is a cross join on purpose }
  Result:= Names > 0;
end;

function TQueryReader.Run(const ASql: TSqlTokens; ASelect: Integer; AComplete: Boolean; out AFirst, ASecond: TSqlToken): Boolean;
begin
  AFirst := Default(TSqlToken);
  ASecond:= Default(TSqlToken);
  FSql  := ASql;
  FItems:= nil;
  FConds:= nil;
  FAt   := ASelect + 1;
  while (FAt < Length(FSql)) and (not FSql[FAt].IsWord('FROM')) do
  begin
    if FSql[FAt].IsSymbol(')') or FSql[FAt].IsSymbol(';') or (FSql[FAt].Kind = stkHole) then Exit(False);
    FAt:= if FSql[FAt].IsSymbol('(') then GroupEnd(FSql, FAt) + 1 else FAt + 1;
  end;
  Inc(FAt);
  FCtes:= CteNames(FSql);
  if (not ReadFrom) or (Length(FItems) < 2) then Exit(False);
  ReadConditions;
  { beyond the end: a bracket is closed in a text that is not here }
  if (FAt > Length(FSql)) or ((FAt = Length(FSql)) and (not AComplete)) then Exit(False);
  for var Cond: TRange in FConds do
    if not Apply(Cond) then Exit(False);
  { two groups in which nothing limits the rows }
  var FreeGroup: Integer:= -1;
  for var Item: TFromItem in FItems do
  begin
    var Limited: Boolean:= False;
    for var Other: TFromItem in FItems do Limited:= Limited or ((Other.Group = Item.Group) and Other.Bound);
    if Limited then Continue;
    if FreeGroup < 0 then
    begin
      FreeGroup:= Item.Group;
      AFirst:= Item.Name;
    end
    else if Item.Group <> FreeGroup then
    begin
      ASecond:= Item.Name;
      Exit(True);
    end;
  end;
  Result:= False;
end;

function FindUnjoinedTables(const ASql: TSqlTokens; AComplete: Boolean): TArray<TSqlHit>;
var
  Reader: TQueryReader;
  First, Second: TSqlToken;
begin
  Result:= nil;
  Reader:= Default(TQueryReader);
  for var I: Integer:= 0 to High(ASql) do
    if ASql[I].IsWord('SELECT') and Reader.Run(ASql, I, AComplete, First, Second) then
      Result:= Result + [SqlHit(RULE_SQL_JOIN, Second, Format(MSG_JOIN, [First.Text, Second.Text]))];
end;

end.
