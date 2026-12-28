unit DRagLint.V200.SqlShape;

{ 2.0 lane RULESQL -- the lexical checks behind the SQL text rules. One SQL text in, its defects out; no file, no index,
  no parse tree. The text may hold SQL_HOLE characters where the program inserts a value it computes: whatever touches a
  hole is unknown and is never reported. Firebird is the main dialect; the checks use nothing another dialect reads
  differently. }

interface

const
  /// <summary>Stands for a part of the SQL text that the program computes at run time.</summary>
  SQL_HOLE = #1;
  /// <summary>Stands between the two words in the Detail of sikJoinedWords.</summary>
  HALVES_MARK = '|';

type
  /// <summary>What a token of a SQL text is; a hole is a part the program computes.</summary>
  TSqlTokenKind = (stkWord, stkQuoted, stkString, stkNumber, stkParam, stkHole, stkSymbol);

  /// <summary>One token of a SQL text; comments and blanks are none.</summary>
  TSqlToken = record
    /// <summary>What it is.</summary>
    Kind: TSqlTokenKind;
    /// <summary>Its first character, 1-based, in the text.</summary>
    Pos : Integer;
    /// <summary>As written, quotes included.</summary>
    Text: string;
    /// <summary>True for this bare word, in any case.</summary>
    /// <param name="AWord">The word.</param>
    /// <returns>False for a quoted name.</returns>
    function IsWord(const AWord: string): Boolean;
    /// <summary>True for this symbol.</summary>
    /// <param name="ASymbol">One or two characters.</param>
    /// <returns>False for any other kind of token.</returns>
    function IsSymbol(const ASymbol: string): Boolean;
    /// <summary>The position after its last character.</summary>
    /// <returns>1-based.</returns>
    function EndPos: Integer;
  end;

  /// <summary>The tokens of a text in order.</summary>
  TSqlTokens = TArray<TSqlToken>;

  /// <summary>What is wrong at one place of a SQL text.</summary>
  TSqlIssueKind = (sikNullCompare, sikNullNotIn, sikInsertNoColumns, sikJoinedWords, sikLeadingWildcard);

  /// <summary>One defect of a SQL text.</summary>
  /// <remarks>
  /// Detail is the text a message shows: the comparison operator, the table, or the two joined words.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V200.SqlShape.InsertWithoutColumns (DRagLint.V200.SqlShape.pas), DRagLint.V200.SqlShape.IssueAt (DRagLint.V200.SqlShape.pas), DRagLint.V200.SqlShape.JoinedAt (DRagLint.V200.SqlShape.pas), DRagLint.V200.SqlShape.LeadingWildcard (DRagLint.V200.SqlShape.pas), DRagLint.V200.SqlShape.NullCompared (DRagLint.V200.SqlShape.pas) (+9 more)</para>
  /// <para>Used in units: DRagLint.V200.SqlRules, DRagLint.V200.SqlShape</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSqlIssue = record
    /// <summary>The defect.</summary>
    Kind  : TSqlIssueKind;
    /// <summary>Its first character, 1-based, in the checked text.</summary>
    Pos   : Integer;
    /// <summary>Its length in characters, at least 1.</summary>
    Len   : Integer;
    /// <summary>The text a message shows.</summary>
    Detail: string;
  end;

/// <summary>True when the text is a SQL statement, or a piece of one that begins with a condition keyword.</summary>
/// <param name="ASql">The text; may hold SQL_HOLE.</param>
/// <returns>False for prose and for text whose first word is no SQL verb.</returns>
/// <remarks>
/// A statement needs its second keyword too (SELECT .. FROM, UPDATE .. SET, INSERT .. INTO).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V200.SqlSource.ReadDfmSqlTexts (DRagLint.V200.SqlSource.pas), DRagLint.V200.SqlSource.TPasSqlTexts.Keep (DRagLint.V200.SqlSource.pas)</para>
/// <para>Calls: DRagLint.V200.SqlShape.IsSqlTokens, DRagLint.V200.SqlShape.TokeniseSql</para>
/// <para>Returns: IsSqlTokens(TokeniseSql(ASql))</para>
/// <seealso cref="DRagLint.V200.SqlShape.IsSqlTokens"/>
/// <seealso cref="DRagLint.V200.SqlShape.TokeniseSql"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LooksLikeSql(const ASql: string): Boolean;

/// <summary>The defects inside one SQL text: NULL compared with = or &lt;&gt;, NULL in a NOT IN list, INSERT without a
/// column list, LIKE with a leading wildcard.</summary>
/// <param name="ASql">The text; may hold SQL_HOLE.</param>
/// <returns>The defects in text order; nil when none.</returns>
/// <remarks>
/// An assignment (UPDATE .. SET X = NULL, a PSQL assignment, a default value) is not a comparison: only a comparison
/// whose left operand follows a condition keyword or an opening bracket is reported.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V200.SqlRules.TFindingList.Check (DRagLint.V200.SqlRules.pas)</para>
/// <para>Calls: DRagLint.V200.SqlShape.IssueAt, DRagLint.V200.SqlShape.TokeniseSql</para>
/// <seealso cref="DRagLint.V200.SqlShape.IssueAt"/>
/// <seealso cref="DRagLint.V200.SqlShape.TokeniseSql"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FindSqlIssues(const ASql: string): TArray<TSqlIssue>;

/// <summary>The places where two string literals were joined with no blank and a SQL keyword ran into its neighbour.</summary>
/// <param name="ASql">The joined text; may hold SQL_HOLE.</param>
/// <param name="ASeams">For each join of two literals the 1-based position of the right one's first character.</param>
/// <returns>The defects in text order; nil when none.</returns>
function FindJoinedWords(const ASql: string; const ASeams: TArray<Integer>): TArray<TSqlIssue>;

/// <summary>Splits a SQL text into tokens.</summary>
/// <param name="ASql">The text; may hold SQL_HOLE.</param>
/// <returns>The tokens; nil for an empty text.</returns>
function TokeniseSql(const ASql: string): TSqlTokens;

/// <summary>The token at an index.</summary>
/// <param name="ATokens">The tokens.</param>
/// <param name="AIndex">Any number.</param>
/// <returns>An empty symbol outside the text.</returns>
function TokenAt(const ATokens: TSqlTokens; AIndex: Integer): TSqlToken;

/// <summary>True for a bare word of the list, in any case.</summary>
/// <param name="AToken">The token.</param>
/// <param name="AWords">The words.</param>
/// <returns>False for any other kind of token.</returns>
function InWords(const AToken: TSqlToken; const AWords: array of string): Boolean;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Character
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  ;

type
  { Splits one SQL text; comments and blanks are dropped. One use per text. }
  TSqlLexer = record
  private
    FSql   : string;
    FPos   : Integer;
    FTokens: TSqlTokens;
    FCount : Integer;
    function Peek(AOffset: Integer): Char;
    procedure Add(AKind: TSqlTokenKind; ALength: Integer);
    procedure SkipTo(const AEnd: string);
    function QuotedLength: Integer;
    function WordLength(AOffset: Integer): Integer;
    function NumberLength: Integer;
    function FormatSpecLength: Integer;
    procedure Symbol;
  public
    function Run(const ASql: string): TSqlTokens;
  end;

const
  LF = #10;
  PAIR = 2;                // characters of a two-character symbol
  FIRST_GROWTH = 64;       // tokens allocated at first
  LONG_KEYWORD = 4;        // a shorter left word is too often the start of an ordinary name
  NULL_WORD = 'NULL';
  FORMAT_SPEC = '^%(\d+:)?-?(\d+|\*)?(\.(\d+|\*))?[sduefgnmxpSDUEFGNMXP]';
  HOLE_SHOWN = '<expr>';  // how a computed part of a pattern reads in a message
  KEY_COLUMN = '(^|_)(id|key|pk|guid|uuid)$';  // a column name that stands for an indexed key
  QUOTED_SPEC ='^%(\d+:)?[sd](?![A-Za-z])';  // the same inside a quoted pattern: '%s%%', not '%smith'
  SUFFIX_FILTER = '^%\.[A-Za-z0-9]{1,8}''?$';  // a file-extension suffix filter: '%.pas', '%.dfm' (2.5 FPFIX25-5)

  PAIRS: array[0..9] of string = ('<>', '!=', '^=', '~=', '<=', '>=', '||', '::', ':=', '=>');
  EQUALITY: array[0..4] of string = ('=', '<>', '!=', '^=', '~=');
  ARITHMETIC: array[0..4] of string = ('+', '-', '*', '/', '||');
  { A comparison stands after one of these; a name after SET, a comma or a statement start is assigned. }
  CONDITION_WORDS: array[0..8] of string = ('WHERE', 'AND', 'OR', 'NOT', 'ON', 'HAVING', 'WHEN', 'IF', 'WHILE');
  { Words that end an operand when it is read backwards. }
  CLAUSE_WORDS: array[0..20] of string = ('WHERE', 'AND', 'OR', 'NOT', 'ON', 'HAVING', 'WHEN', 'IF', 'WHILE', 'SET', 'SELECT', 'FROM',
    'THEN', 'ELSE', 'END', 'BEGIN', 'DO', 'IN', 'VALUES', 'BY', 'CASE');
  FRAGMENT_WORDS: array[0..3] of string = ('WHERE', 'HAVING', 'AND', 'OR');
  DDL_WORDS: array[0..2] of string = ('CREATE', 'ALTER', 'RECREATE');
  DDL_OBJECTS: array[0..5] of string = ('TABLE', 'VIEW', 'TRIGGER', 'PROCEDURE', 'FUNCTION', 'INDEX');
  RIGHT_WORDS: array[0..20] of string = ('WHERE', 'FROM', 'AND', 'OR', 'ON', 'ORDER', 'GROUP', 'HAVING', 'UNION', 'JOIN', 'INNER', 'LEFT',
    'RIGHT', 'FULL', 'CROSS', 'SET', 'VALUES', 'SELECT', 'INTO', 'LIKE', 'BETWEEN');
  LEFT_WORDS: array[0..9] of string = ('SELECT', 'FROM', 'WHERE', 'JOIN', 'INTO', 'UPDATE', 'HAVING', 'DISTINCT', 'BETWEEN', 'UNION');
  { Keywords that begin or end with another one. }
  WHOLE_WORDS: array[0..3] of string = ('ORDER', 'OUTER', 'INNER', 'INTO');

function IsSqlStart(AChar: Char): Boolean;
begin
  Result:= AChar.IsLetter or (AChar = '_');
end;

function IsSqlChar(AChar: Char): Boolean;
begin
  Result:= AChar.IsLetterOrDigit or CharInSet(AChar, ['_', '$']);
end;

{ ---- TSqlToken ---- }

function TSqlToken.IsWord(const AWord: string): Boolean;
begin
  Result:= (Kind = stkWord) and SameText(Text, AWord);
end;

function TSqlToken.IsSymbol(const ASymbol: string): Boolean;
begin
  Result:= (Kind = stkSymbol) and (Text = ASymbol);
end;

function TSqlToken.EndPos: Integer;
begin
  Result:= Pos + Length(Text);
end;

{ ---- TSqlLexer ---- }

function TSqlLexer.Peek(AOffset: Integer): Char;
begin
  Result:= if FPos + AOffset <= Length(FSql) then FSql[FPos + AOffset] else #0;
end;

procedure TSqlLexer.Add(AKind: TSqlTokenKind; ALength: Integer);
begin
  if FCount = Length(FTokens) then SetLength(FTokens, if FCount = 0 then FIRST_GROWTH else FCount * PAIR);
  FTokens[FCount].Kind:= AKind;
  FTokens[FCount].Pos := FPos;
  FTokens[FCount].Text:= Copy(FSql, FPos, ALength);
  Inc(FCount);
  Inc(FPos, ALength);
end;

procedure TSqlLexer.SkipTo(const AEnd: string);
begin
  var Last: Integer:= PosEx(AEnd, FSql, FPos + PAIR);
  FPos:= if Last = 0 then Length(FSql) + 1 else Last + Length(AEnd);
end;

{ A doubled quote stays inside the token. }
function TSqlLexer.QuotedLength: Integer;
begin
  var Quote: Char:= Peek(0);
  var Last: Integer:= FPos;
  repeat
    Last:= PosEx(Quote, FSql, Last + 1);
    if Last = 0 then Exit(Length(FSql) - FPos + 1);
    if (Last < Length(FSql)) and (FSql[Last + 1] = Quote) then Inc(Last)
    else Exit(Last - FPos + 1);
  until False;
end;

function TSqlLexer.WordLength(AOffset: Integer): Integer;
begin
  Result:= AOffset;
  while IsSqlChar(Peek(Result)) do Inc(Result);
end;

function TSqlLexer.NumberLength: Integer;
begin
  Result:= 1;
  while CharInSet(Peek(Result), ['0'..'9', '.']) do Inc(Result);
end;

{ %s, %d, %0:s of a Format text outside quotes: the program fills it in. }
function TSqlLexer.FormatSpecLength: Integer;
const
  LONGEST = 16;
begin
  if Peek(0) <> '%' then Exit(0);
  var M: TMatch:= TRegEx.Match(Copy(FSql, FPos, LONGEST), FORMAT_SPEC);
  Result:= if M.Success then M.Length else 0;
end;

procedure TSqlLexer.Symbol;
begin
  Add(stkSymbol, if MatchStr(Peek(0) + Peek(1), PAIRS) then PAIR else 1);
end;

function TSqlLexer.Run(const ASql: string): TSqlTokens;
begin
  FSql   := ASql;
  FPos   := 1;
  FTokens:= nil;
  FCount := 0;
  while FPos <= Length(FSql) do
  begin
    var C: Char:= Peek(0);
    if C = SQL_HOLE then Add(stkHole, 1)
    else if C <= ' ' then Inc(FPos)
    else if C = '''' then Add(stkString, QuotedLength)
    else if CharInSet(C, ['"', '`']) then Add(stkQuoted, QuotedLength)
    else if (C = '-') and (Peek(1) = '-') then SkipTo(LF)
    else if (C = '/') and (Peek(1) = '*') then SkipTo('*/')
    else if IsSqlStart(C) then Add(stkWord, WordLength(1))
    else if C.IsDigit then Add(stkNumber, NumberLength)
    else if CharInSet(C, [':', '@']) and IsSqlStart(Peek(1)) then Add(stkParam, WordLength(1))
    else if C = '?' then Add(stkParam, 1)
    else if CharInSet(C, ['&', '!']) and IsSqlStart(Peek(1)) then Add(stkHole, WordLength(1))
    else if (C = '%') and (FormatSpecLength > 0) then Add(stkHole, FormatSpecLength)
    else Symbol;
  end;
  SetLength(FTokens, FCount);
  Result:= FTokens;
end;

function TokeniseSql(const ASql: string): TSqlTokens;
begin
  var Lexer: TSqlLexer:= Default(TSqlLexer);
  Result:= Lexer.Run(ASql);
end;

function InWords(const AToken: TSqlToken; const AWords: array of string): Boolean;
begin
  Result:= (AToken.Kind = stkWord) and MatchText(AToken.Text, AWords);
end;

function HasWordAfter(const ATokens: TSqlTokens; AFrom: Integer; const AWords: array of string): Boolean;
begin
  for var I: Integer:= AFrom + 1 to High(ATokens) do
    if InWords(ATokens[I], AWords) then Exit(True);
  Result:= False;
end;

function IsEquality(const AToken: TSqlToken): Boolean;
begin
  Result:= (AToken.Kind = stkSymbol) and MatchStr(AToken.Text, EQUALITY);
end;

function HasEquality(const ATokens: TSqlTokens): Boolean;
begin
  for var T: TSqlToken in ATokens do
    if IsEquality(T) then Exit(True);
  Result:= False;
end;

{ The token at AIndex; an empty symbol outside the text. }
function TokenAt(const ATokens: TSqlTokens; AIndex: Integer): TSqlToken;
begin
  if (AIndex >= 0) and (AIndex < Length(ATokens)) then Exit(ATokens[AIndex]);
  Result:= Default(TSqlToken);
  Result.Kind:= stkSymbol;
end;

function IsSqlTokens(const ATokens: TSqlTokens): Boolean;
begin
  var First: Integer:= 0;
  while (First < Length(ATokens)) and ((ATokens[First].Kind = stkHole) or ATokens[First].IsSymbol('(')) do Inc(First);
  var Verb: TSqlToken:= TokenAt(ATokens, First);
  var Next: TSqlToken:= TokenAt(ATokens, First + 1);
  if InWords(Verb, ['SELECT', 'UNION']) then Result:= HasWordAfter(ATokens, First, ['FROM'])
  else if Verb.IsWord('WITH') then Result:= HasWordAfter(ATokens, First, ['AS']) and HasWordAfter(ATokens, First, ['SELECT'])
  else if Verb.IsWord('UPDATE') then Result:= HasWordAfter(ATokens, First, ['SET', 'INTO'])
  else if InWords(Verb, DDL_WORDS) then Result:= HasWordAfter(ATokens, First, DDL_OBJECTS)
  else if InWords(Verb, FRAGMENT_WORDS) then Result:= HasEquality(ATokens)
  else if Verb.IsWord('DELETE') then Result:= Next.IsWord('FROM')
  else if Verb.IsWord('EXECUTE') then Result:= Next.IsWord('BLOCK')
  else Result:= InWords(Verb, ['INSERT', 'REPLACE', 'MERGE']) and InWords(Next, ['INTO', 'OR']);
end;
function LooksLikeSql(const ASql: string): Boolean;
begin
  Result:= IsSqlTokens(TokeniseSql(ASql));
end;

{ ---- the checks ---- }

function Issue(AKind: TSqlIssueKind; const AFirst, ALast: TSqlToken; const ADetail: string): TSqlIssue;
begin
  Result.Kind  := AKind;
  Result.Pos   := AFirst.Pos;
  Result.Len   := ALast.EndPos - AFirst.Pos;
  Result.Detail:= ADetail;
end;

{ The index of the bracket that opens the group ending at AClose; -1 = none. }
function OpeningOf(const ATokens: TSqlTokens; AClose: Integer): Integer;
begin
  var Depth: Integer:= 0;
  for var I: Integer:= AClose downto 0 do
    if ATokens[I].IsSymbol(')') then Inc(Depth)
    else if ATokens[I].IsSymbol('(') then
    begin
      Dec(Depth);
      if Depth = 0 then Exit(I);
    end;
  Result:= -1;
end;

{ A name, a value, a call or a bracket group read backwards from ALast: its first token, -1 when it is none of them. }
function TermStart(const ATokens: TSqlTokens; ALast: Integer): Integer;
begin
  Result:= ALast;
  if Result < 0 then Exit;
  if ATokens[Result].IsSymbol(')') then
  begin
    Result:= OpeningOf(ATokens, Result);
    if Result <= 0 then Exit(-1);
    { F(..): the name belongs to the term }
    if (ATokens[Result - 1].Kind <> stkWord) or InWords(ATokens[Result - 1], CLAUSE_WORDS) then Exit;
    Dec(Result);
  end
  else if (ATokens[Result].Kind = stkSymbol) or InWords(ATokens[Result], CLAUSE_WORDS) then Exit(-1);
  { T.X, and a hole that touches a name }
  while Result > 0 do
    if ATokens[Result - 1].IsSymbol('.') and (Result > 1) then Dec(Result, PAIR)
    else if (ATokens[Result - 1].EndPos = ATokens[Result].Pos) and ((ATokens[Result].Kind = stkHole) or (ATokens[Result - 1].Kind = stkHole)) then Dec(Result)
    else Break;
end;

{ True when the expression that ends at ALast is the left side of a comparison: a condition keyword or ( stands before it. }
function IsConditionOperand(const ATokens: TSqlTokens; ALast: Integer): Boolean;
begin
  var First: Integer:= TermStart(ATokens, ALast);
  while (First > 0) and (ATokens[First - 1].Kind = stkSymbol) and MatchStr(ATokens[First - 1].Text, ARITHMETIC) do
    First:= TermStart(ATokens, First - PAIR);
  Result:= (First > 0) and (ATokens[First - 1].IsSymbol('(') or InWords(ATokens[First - 1], CONDITION_WORDS));
end;

{ True when a comparison may begin right after the token; NOT is none: 'A INTEGER NOT NULL = 1' gives a default value. }
function StartsComparison(const ABefore: TSqlToken): Boolean;
begin
  Result:= ABefore.IsSymbol('(') or (InWords(ABefore, CONDITION_WORDS) and (not ABefore.IsWord('NOT')));
end;

{ X = NULL and NULL = X. }
function NullCompared(const ATokens: TSqlTokens; AAt: Integer; out AIssue: TSqlIssue): Boolean;
begin
  AIssue:= Default(TSqlIssue);
  var Null: TSqlToken:= TokenAt(ATokens, AAt);
  var Before: TSqlToken:= TokenAt(ATokens, AAt - 1);
  var After: TSqlToken:= TokenAt(ATokens, AAt + 1);
  Result:= IsEquality(Before) and IsConditionOperand(ATokens, AAt - PAIR);
  if Result then
  begin
    AIssue:= Issue(sikNullCompare, Before, Null, Before.Text);
    Exit;
  end;
  Result:= IsEquality(After) and StartsComparison(Before) and (not TokenAt(ATokens, AAt + PAIR).IsWord(NULL_WORD));
  if Result then AIssue:= Issue(sikNullCompare, Null, After, After.Text);
end;

{ ( or , or ): the limits of one item of a list. }
function IsItemEdge(const AToken: TSqlToken): Boolean;
begin
  Result:= (AToken.Kind = stkSymbol) and MatchStr(AToken.Text, ['(', ',', ')']);
end;

{ NOT IN (1, NULL): a bare NULL item of the list itself. }
function NullInNotIn(const ATokens: TSqlTokens; AIn: Integer; out AIssue: TSqlIssue): Boolean;
begin
  Result:= False;
  AIssue:= Default(TSqlIssue);
  if (not TokenAt(ATokens, AIn - 1).IsWord('NOT')) or (not TokenAt(ATokens, AIn + 1).IsSymbol('(')) then Exit;
  var Depth: Integer:= 0;
  for var I: Integer:= AIn + 1 to High(ATokens) do
  begin
    var Token: TSqlToken:= TokenAt(ATokens, I);
    if Token.IsSymbol('(') then Inc(Depth)
    else if Token.IsSymbol(')') then Dec(Depth)
    else if (Depth = 1) and Token.IsWord(NULL_WORD) and IsItemEdge(TokenAt(ATokens, I - 1)) and IsItemEdge(TokenAt(ATokens, I + 1)) then
    begin
      AIssue:= Issue(sikNullNotIn, Token, Token, NULL_WORD);
      Exit(True);
    end;
    if Depth = 0 then Exit;
  end;
end;

{ INSERT INTO T VALUES / SELECT / (SELECT: a name written out in full, then no column list. }
function InsertWithoutColumns(const ATokens: TSqlTokens; AInto: Integer; out AIssue: TSqlIssue): Boolean;
const
  INSERT_REACH = 3;  // INSERT OR REPLACE INTO
begin
  AIssue:= Default(TSqlIssue);
  var Verb: Integer:= AInto - 1;
  while (AInto - Verb < INSERT_REACH) and (not InWords(TokenAt(ATokens, Verb), ['INSERT', 'REPLACE'])) do Dec(Verb);
  if not InWords(TokenAt(ATokens, Verb), ['INSERT', 'REPLACE']) then Exit(False);
  var At: Integer:= AInto + 1;
  while TokenAt(ATokens, At + 1).IsSymbol('.') do Inc(At, PAIR);
  var Table: TSqlToken:= TokenAt(ATokens, At);
  if Table.Kind not in [stkWord, stkQuoted] then Exit(False);
  var Source: TSqlToken:= TokenAt(ATokens, At + 1);
  if Source.IsSymbol('(') then Result:= InWords(TokenAt(ATokens, At + PAIR), ['SELECT', 'WITH'])
  else Result:= InWords(Source, ['VALUES', 'SELECT', 'WITH']);
  if Result then AIssue:= Issue(sikInsertNoColumns, TokenAt(ATokens, Verb), Table, AnsiDequotedStr(Table.Text, '"'));
end;

{ id = :id: a key column compared for equality with a parameter, a number or a text. }
function IsKeyEquality(const ATokens: TSqlTokens; AEq: Integer): Boolean;
begin
  var Column: TSqlToken:= TokenAt(ATokens, AEq - 1);
  var Value : TSqlToken:= TokenAt(ATokens, AEq + 1);
  Result:= (Column.Kind in [stkWord, stkQuoted]) and (Value.Kind in [stkParam, stkNumber, stkString])
    and TRegEx.IsMatch(AnsiDequotedStr(Column.Text, '"'), KEY_COLUMN, [roIgnoreCase]);
end;

{ A key column AND-ed with the LIKE (same WHERE group, no OR between): the key narrows the rows, so the wildcard scans few. }
function KeyEqualityBeside(const ATokens: TSqlTokens; ALike: Integer): Boolean;
begin
  Result:= False;
  var Depth: Integer:= 0;
  for var I: Integer:= ALike - 1 downto 0 do  // back to the start of the group
  begin
    var Token: TSqlToken:= TokenAt(ATokens, I);
    if Token.IsSymbol(')') then Inc(Depth)
    else if Token.IsSymbol('(') then
    begin
      if Depth = 0 then Break;
      Dec(Depth);
    end
    else if Depth = 0 then
    begin
      if Token.IsWord('OR') then Exit(False);
      if Token.IsWord('WHERE') then Break;
      if Token.IsSymbol('=') and IsKeyEquality(ATokens, I) then Exit(True);
    end;
  end;
  Depth:= 0;
  for var I: Integer:= ALike + 1 to High(ATokens) do  // forward to the end of the group
  begin
    var Token: TSqlToken:= TokenAt(ATokens, I);
    if Token.IsSymbol('(') then Inc(Depth)
    else if Token.IsSymbol(')') then
    begin
      if Depth = 0 then Break;
      Dec(Depth);
    end
    else if Depth = 0 then
    begin
      if InWords(Token, ['OR', 'GROUP', 'ORDER', 'HAVING', 'UNION']) then Break;
      if Token.IsSymbol('=') and IsKeyEquality(ATokens, I) then Exit(True);
    end;
  end;
end;

{ LIKE '%x'. '%s' may be a Format place holder, NOT LIKE never uses an index, a key equality AND-ed beside it narrows the scan and a
  file-extension suffix filter ('%.pas': one dot and a short extension, no other wildcard) is the extension test of a small catalog
  table (2.5 FPFIX25-5): all silent. A contains-search ('%smith%') and any other leading wildcard still report. }
function LeadingWildcard(const ATokens: TSqlTokens; ALike: Integer; out AIssue: TSqlIssue): Boolean;
begin
  AIssue:= Default(TSqlIssue);
  var Value: TSqlToken:= TokenAt(ATokens, ALike + 1);
  if TokenAt(ATokens, ALike - 1).IsWord('NOT') or (Value.Kind <> stkString) then Exit(False);
  if KeyEqualityBeside(ATokens, ALike) then Exit(False);
  var Pattern: string:= Copy(Value.Text, PAIR, MaxInt);
  Result:= Pattern.StartsWith('%') and (not TRegEx.IsMatch(Pattern, QUOTED_SPEC)) and (not TRegEx.IsMatch(Pattern, SUFFIX_FILTER));
  if Result then AIssue:= Issue(sikLeadingWildcard, TokenAt(ATokens, ALike), Value, Value.Text.Replace(SQL_HOLE, HOLE_SHOWN));
end;
{ The check the word at AAt asks for. }
function IssueAt(const ATokens: TSqlTokens; AAt: Integer; out AIssue: TSqlIssue): Boolean;
begin
  var Token: TSqlToken:= TokenAt(ATokens, AAt);
  if Token.IsWord(NULL_WORD) then Exit(NullCompared(ATokens, AAt, AIssue));
  if Token.IsWord('IN') then Exit(NullInNotIn(ATokens, AAt, AIssue));
  if Token.IsWord('INTO') then Exit(InsertWithoutColumns(ATokens, AAt, AIssue));
  if Token.IsWord('LIKE') then Exit(LeadingWildcard(ATokens, AAt, AIssue));
  AIssue:= Default(TSqlIssue);
  Result:= False;
end;

function FindSqlIssues(const ASql: string): TArray<TSqlIssue>;
var
  Found: TSqlIssue;
begin
  Result:= nil;
  var Tokens: TSqlTokens:= TokeniseSql(ASql);
  for var I: Integer:= 0 to High(Tokens) do
    if IssueAt(Tokens, I, Found) then Result:= Result + [Found];
end;

{ 'FROM T' + 'WHERE': the two halves of the word at the join, when one of them is a keyword. }
function JoinedAt(const AToken: TSqlToken; ASeam: Integer; out AIssue: TSqlIssue): Boolean;
begin
  Result:= False;
  AIssue:= Default(TSqlIssue);
  if AToken.Kind not in [stkWord, stkParam] then Exit;
  if (ASeam <= AToken.Pos) or (ASeam >= AToken.EndPos) then Exit;
  var Left : string:= Copy(AToken.Text, 1, ASeam - AToken.Pos);
  var Right: string:= Copy(AToken.Text, ASeam - AToken.Pos + 1, MaxInt);
  if MatchText(AToken.Text, WHOLE_WORDS) or Left.EndsWith('_') or Right.StartsWith('_') then Exit;
  Result:= MatchText(Right, RIGHT_WORDS) or ((Length(Left) >= LONG_KEYWORD) and MatchText(Left, LEFT_WORDS) and IsSqlStart(Right[1]));
  if not Result then Exit;
  AIssue:= Issue(sikJoinedWords, AToken, AToken, Left + HALVES_MARK + Right);
  AIssue.Pos:= ASeam;
  AIssue.Len:= Length(Right);
end;

function FindJoinedWords(const ASql: string; const ASeams: TArray<Integer>): TArray<TSqlIssue>;
var
  Found: TSqlIssue;
begin
  Result:= nil;
  if Length(ASeams) = 0 then Exit;
  for var T: TSqlToken in TokeniseSql(ASql) do
    for var Seam: Integer in ASeams do
      if JoinedAt(T, Seam, Found) then Result:= Result + [Found];
end;

end.
