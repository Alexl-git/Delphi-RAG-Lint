unit DRagLint.V314.SqlLiterals;

{ drag-lint 2.14, repository rules: the literals of two kinds of SQL text.
    a CHECK of a column or a domain -- which values it lets through, when it is a list of values
    an INSERT or an UPDATE          -- which column gets which literal or parameter
  Pure text in, records out. What is not a plain list or a plain literal is said to be unknown, never guessed. }

interface

type
  /// <summary>What stands where a value is expected.</summary>
  /// <remarks>slkOther: an expression, or anything that is not one literal.</remarks>
  TSqlLiteralKind = (slkOther, slkText, slkNumber, slkNull, slkParam, slkDefault);

  /// <summary>One value of a SQL text.</summary>
  TSqlLiteral = record
    /// <summary>What it is.</summary>
    Kind: TSqlLiteralKind;
    /// <summary>The text without quotes, the number as written, or the parameter's name without the colon; '' for the other kinds.</summary>
    Text: string;
    /// <summary>The literal as SQL writes it: 'A' in quotes, a number without.</summary>
    /// <returns>For a message.</returns>
    function Shown: string;
  end;

  /// <summary>One column an INSERT or UPDATE writes.</summary>
  TSqlWrite = record
    /// <summary>Upper-case column name without quotes.</summary>
    Column: string;
    /// <summary>What it gets.</summary>
    Value: TSqlLiteral;
  end;

/// <summary>The columns an INSERT, UPDATE OR INSERT or UPDATE writes, each with its value.</summary>
/// <param name="ASql">One statement.</param>
/// <returns>nil for every other statement, for an INSERT without a column list and for a text with a macro in the list. INSERT .. SELECT
/// gives its columns with values of kind slkOther.</returns>
function SqlWritesOf(const ASql: string): TArray<TSqlWrite>;

/// <summary>The values a CHECK lets into a column.</summary>
/// <param name="ACheck">The CHECK as Firebird keeps it, with or without the word CHECK.</param>
/// <param name="AColumn">Column name; VALUE for the CHECK of a domain.</param>
/// <param name="AValues">Receives the values.</param>
/// <returns>True when every value the CHECK accepts for the column is in AValues. False when it is no list of values.</returns>
/// <remarks>Read are IN, =, IS NULL, OR, AND and brackets. NULL is not listed: a CHECK never refuses it.</remarks>
function CheckValues(const ACheck, AColumn: string; out AValues: TArray<TSqlLiteral>): Boolean;

/// <summary>The number a literal stands for.</summary>
/// <param name="ALiteral">A number, or a text that is one.</param>
/// <param name="AValue">Receives the number.</param>
/// <returns>False for every other literal.</returns>
function LiteralNumber(const ALiteral: TSqlLiteral; out AValue: Double): Boolean;

/// <summary>A literal of the given kind.</summary>
/// <param name="AKind">What it is.</param>
/// <param name="AText">Its text.</param>
/// <returns>The record.</returns>
function SqlLiteral(AKind: TSqlLiteralKind; const AText: string = ''): TSqlLiteral;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Character
  , System.Math
  , System.Generics.Collections
  ;

const
  QUOTE = '''';
  NAME_QUOTE = '"';
  OPEN_BRACKET = '(';
  CLOSE_BRACKET = ')';
  COMMA = ',';
  EQUALS = '=';
  W_AND = 'AND';
  W_OR = 'OR';
  W_IS = 'IS';
  W_IN = 'IN';
  W_NULL = 'NULL';
  W_UPDATE = 'UPDATE';
  W_INSERT = 'INSERT';
  SET_END: array[0..4] of string = ('WHERE', 'ORDER', 'ROWS', 'RETURNING', 'PLAN');
  THREE = 3;
  LAST_OF_THREE = 2;
  IN_LIST_START = 3;  // COL IN ( first

type
  TTokenKind = (tkWord, tkName, tkText, tkNumber, tkParam, tkMark);

  TToken = record
    Kind: TTokenKind;
    Text: string;   // a word in upper case, a quoted name and a text without quotes
  end;

  TTokens = TArray<TToken>;

  TTokenReader = record
  strict private
    FSql: string;
    FPos: Integer;
    FList: TTokens;
    function Peek(AOffset: Integer): Char;
    procedure Add(AKind: TTokenKind; const AText: string);
    procedure SkipTo(const AEnd: string);
    procedure ReadQuoted(AKind: TTokenKind);
    procedure ReadWord;
    procedure ReadNumber;
    procedure ReadParam;
  public
    function Run(const ASql: string): TTokens;
  end;

{ ---- the words of a SQL text ---- }

function TTokenReader.Peek(AOffset: Integer): Char;
begin
  Result:= if FPos + AOffset <= Length(FSql) then FSql[FPos + AOffset] else #0;
end;

procedure TTokenReader.Add(AKind: TTokenKind; const AText: string);
begin
  var LToken: TToken:= Default(TToken);
  LToken.Kind:= AKind;
  LToken.Text:= AText;
  FList:= FList + [LToken];
end;

procedure TTokenReader.SkipTo(const AEnd: string);
begin
  var LEnd: Integer:= Pos(AEnd, FSql, FPos);
  FPos:= if LEnd = 0 then Length(FSql) + 1 else LEnd + Length(AEnd);
end;

{ A quoted part; a doubled quote stands for one. }
procedure TTokenReader.ReadQuoted(AKind: TTokenKind);
begin
  var LQuote: Char:= Peek(0);
  var LText: string:= '';
  Inc(FPos);
  while FPos <= Length(FSql) do
  begin
    if Peek(0) <> LQuote then LText:= LText + Peek(0)  // dl:ok concat-in-loop@9712 -- one short literal of a statement
    else if Peek(1) = LQuote then
    begin
      LText:= LText + LQuote;  // dl:ok concat-in-loop@479e -- one short literal of a statement
      Inc(FPos);
    end
    else Break;
    Inc(FPos);
  end;
  Inc(FPos);
  Add(AKind, LText);
end;

function IsWordChar(AChar: Char): Boolean;
begin
  Result:= AChar.IsLetterOrDigit or (AChar = '_') or (AChar = '$');
end;

procedure TTokenReader.ReadWord;
begin
  var LStart: Integer:= FPos;
  while IsWordChar(Peek(0)) do Inc(FPos);
  Add(tkWord, Copy(FSql, LStart, FPos - LStart).ToUpper);
end;

{ 12, 1.5, .5, 1E3; whatever sticks to it (0x1F) is a word of its own, and two words are no literal. }
procedure TTokenReader.ReadNumber;
begin
  var LStart: Integer:= FPos;
  while Peek(0).IsDigit do Inc(FPos);
  if Peek(0) = '.' then
  begin
    Inc(FPos);
    while Peek(0).IsDigit do Inc(FPos);
  end;
  Add(tkNumber, Copy(FSql, LStart, FPos - LStart));
end;

procedure TTokenReader.ReadParam;
begin
  Inc(FPos);
  if Peek(0) = NAME_QUOTE then
  begin
    ReadQuoted(tkParam);
    Exit;
  end;
  var LStart: Integer:= FPos;
  while IsWordChar(Peek(0)) do Inc(FPos);
  Add(tkParam, Copy(FSql, LStart, FPos - LStart));
end;

function TTokenReader.Run(const ASql: string): TTokens;
begin
  FSql:= ASql;
  FPos:= 1;
  FList:= nil;
  while FPos <= Length(FSql) do
  begin
    var LChar: Char:= Peek(0);
    if LChar <= ' ' then Inc(FPos)
    else if (LChar = '-') and (Peek(1) = '-') then SkipTo(#10)
    else if (LChar = '/') and (Peek(1) = '*') then SkipTo('*/')
    else if LChar = QUOTE then ReadQuoted(tkText)
    else if LChar = NAME_QUOTE then ReadQuoted(tkName)
    else if LChar.IsDigit or ((LChar = '.') and Peek(1).IsDigit) then ReadNumber
    else if IsWordChar(LChar) then ReadWord
    else if (LChar = ':') and (IsWordChar(Peek(1)) or (Peek(1) = NAME_QUOTE)) then ReadParam
    else
    begin
      Add(tkMark, LChar);
      Inc(FPos);
    end;
  end;
  Result:= FList;
end;

function TokensOf(const ASql: string): TTokens;
begin
  var LReader: TTokenReader:= Default(TTokenReader);
  Result:= LReader.Run(ASql);
end;

function IsMark(const ATokens: TTokens; AAt: Integer; const AMark: string): Boolean;
begin
  Result:= InRange(AAt, 0, High(ATokens)) and (ATokens[AAt].Kind = tkMark) and (ATokens[AAt].Text = AMark);
end;

function IsWord(const ATokens: TTokens; AAt: Integer; const AWord: string): Boolean;
begin
  Result:= InRange(AAt, 0, High(ATokens)) and (ATokens[AAt].Kind = tkWord) and (ATokens[AAt].Text = AWord);
end;

function IsName(const ATokens: TTokens; AAt: Integer): Boolean;
begin
  Result:= InRange(AAt, 0, High(ATokens)) and (ATokens[AAt].Kind in [tkWord, tkName]);
end;

{ The bracket that closes the one at AAt; -1 when there is none. }
function ClosingOf(const ATokens: TTokens; AAt: Integer): Integer;
begin
  var LDepth: Integer:= 0;
  for var I: Integer:= AAt to High(ATokens) do
  begin
    if IsMark(ATokens, I, OPEN_BRACKET) then Inc(LDepth)
    else if IsMark(ATokens, I, CLOSE_BRACKET) then
    begin
      Dec(LDepth);
      if LDepth = 0 then Exit(I);
    end;
  end;
  Result:= -1;
end;

type
  TSpan = record
    First: Integer;
    Last: Integer;
  end;

  TSpans = TArray<TSpan>;

function SpanOf(AFirst, ALast: Integer): TSpan;
begin
  Result.First:= AFirst;
  Result.Last:= ALast;
end;

{ The parts of a list between brackets. }
function ListParts(const ATokens: TTokens; AFirst, ALast: Integer): TSpans;
begin
  Result:= nil;
  var LStart: Integer:= AFirst;
  var LAt: Integer:= AFirst;
  while LAt <= ALast do
  begin
    if IsMark(ATokens, LAt, OPEN_BRACKET) then
    begin
      LAt:= ClosingOf(ATokens, LAt);
      if (LAt < 0) or (LAt > ALast) then Exit(nil);
    end
    else if IsMark(ATokens, LAt, COMMA) then
    begin
      Result:= Result + [SpanOf(LStart, LAt - 1)];
      LStart:= LAt + 1;
    end;
    Inc(LAt);
  end;
  Result:= Result + [SpanOf(LStart, ALast)];
end;

{ ---- literals ---- }

function SqlLiteral(AKind: TSqlLiteralKind; const AText: string): TSqlLiteral;
begin
  Result.Kind:= AKind;
  Result.Text:= AText;
end;

function TSqlLiteral.Shown: string;
begin
  case Kind of
    slkText: Result:= QuotedStr(Text);
    slkNumber: Result:= Text;
    slkNull: Result:= W_NULL;
  else
    Result:= '';
  end;
end;

function LiteralNumber(const ALiteral: TSqlLiteral; out AValue: Double): Boolean;
begin
  AValue:= 0;
  Result:= (ALiteral.Kind in [slkText, slkNumber]) and TryStrToFloat(ALiteral.Text.Trim, AValue, TFormatSettings.Invariant);
end;

{ The one literal between two tokens. }
function LiteralAt(const ATokens: TTokens; const ASpan: TSpan): TSqlLiteral;
begin
  Result:= SqlLiteral(slkOther);
  if ASpan.First = ASpan.Last then
  begin
    var LToken: TToken:= ATokens[ASpan.First];
    case LToken.Kind of
      tkText: Result:= SqlLiteral(slkText, LToken.Text);
      tkNumber: Result:= SqlLiteral(slkNumber, LToken.Text);
      tkParam: Result:= SqlLiteral(slkParam, LToken.Text);
      tkWord:
        if LToken.Text = W_NULL then Result:= SqlLiteral(slkNull)
        else if LToken.Text = 'DEFAULT' then Result:= SqlLiteral(slkDefault);
    else
      Exit;
    end;
  end
  else if (ASpan.First + 1 = ASpan.Last) and (ATokens[ASpan.Last].Kind = tkNumber) then
  begin
    if IsMark(ATokens, ASpan.First, '-') then Result:= SqlLiteral(slkNumber, '-' + ATokens[ASpan.Last].Text)
    else if IsMark(ATokens, ASpan.First, '+') then Result:= SqlLiteral(slkNumber, ATokens[ASpan.Last].Text);
  end;
end;

{ ---- INSERT and UPDATE ---- }

{ INSERT INTO t (a, b) VALUES (1, :b); AInto is the word INTO. }
function InsertWrites(const ATokens: TTokens; AInto: Integer): TArray<TSqlWrite>;
begin
  Result:= nil;
  var LOpen: Integer:= AInto + 2;
  if not (IsName(ATokens, AInto + 1) and IsMark(ATokens, LOpen, OPEN_BRACKET)) then Exit;
  var LClose: Integer:= ClosingOf(ATokens, LOpen);
  if LClose < 0 then Exit;
  var LColumns: TSpans:= ListParts(ATokens, LOpen + 1, LClose - 1);
  var LValues: TSpans:= nil;
  if IsWord(ATokens, LClose + 1, 'VALUES') and IsMark(ATokens, LClose + 2, OPEN_BRACKET) then
  begin
    var LEnd: Integer:= ClosingOf(ATokens, LClose + 2);
    if LEnd < 0 then Exit;
    LValues:= ListParts(ATokens, LClose + THREE, LEnd - 1);
    if Length(LValues) <> Length(LColumns) then Exit;
  end;
  for var I: Integer:= 0 to High(LColumns) do
  begin
    if (LColumns[I].First <> LColumns[I].Last) or not IsName(ATokens, LColumns[I].First) then Exit(nil);
    var LWrite: TSqlWrite:= Default(TSqlWrite);
    LWrite.Column:= ATokens[LColumns[I].First].Text.ToUpper;
    if LValues <> nil then LWrite.Value:= LiteralAt(ATokens, LValues[I]);
    Result:= Result + [LWrite];
  end;
end;

{ The end of the SET list: the first word at the outer level that starts another part of the statement. }
function SetEnd(const ATokens: TTokens; AFirst: Integer): Integer;
begin
  Result:= AFirst;
  while Result <= High(ATokens) do
  begin
    if IsMark(ATokens, Result, OPEN_BRACKET) then
    begin
      Result:= ClosingOf(ATokens, Result);
      if Result < 0 then Exit;
    end
    else if IsMark(ATokens, Result, ';') then Break
    else if (ATokens[Result].Kind = tkWord) and MatchStr(ATokens[Result].Text, SET_END) then Break;
    Inc(Result);
  end;
  Dec(Result);
end;

{ UPDATE t [[AS] x] SET a = 1, x.b = :b WHERE ..; ASet is the word SET. }
function UpdateWrites(const ATokens: TTokens; ASet: Integer): TArray<TSqlWrite>;
begin
  Result:= nil;
  var LLast: Integer:= SetEnd(ATokens, ASet + 1);
  if LLast <= ASet then Exit;
  for var LPart: TSpan in ListParts(ATokens, ASet + 1, LLast) do
  begin
    var LName: Integer:= LPart.First;
    if IsMark(ATokens, LName + 1, '.') then Inc(LName, 2);
    if not IsName(ATokens, LName) or not IsMark(ATokens, LName + 1, EQUALS) or (LName + 2 > LPart.Last) then Exit(nil);
    var LWrite: TSqlWrite:= Default(TSqlWrite);
    LWrite.Column:= ATokens[LName].Text.ToUpper;
    LWrite.Value:= LiteralAt(ATokens, SpanOf(LName + 2, LPart.Last));
    Result:= Result + [LWrite];
  end;
end;

function SqlWritesOf(const ASql: string): TArray<TSqlWrite>;
const
  UPDATE_OR_INSERT_INTO = 3;
  LONGEST_ALIAS = 2;
begin
  Result:= nil;
  var LTokens: TTokens:= TokensOf(ASql);
  if IsWord(LTokens, 0, W_INSERT) and IsWord(LTokens, 1, 'INTO') then Exit(InsertWrites(LTokens, 1));
  if not IsWord(LTokens, 0, W_UPDATE) then Exit;
  if IsWord(LTokens, 1, W_OR) and IsWord(LTokens, 2, W_INSERT) then Exit(InsertWrites(LTokens, UPDATE_OR_INSERT_INTO));
  for var LSet: Integer:= 2 to 2 + LONGEST_ALIAS do
  begin
    if IsWord(LTokens, LSet, 'SET') then Exit(UpdateWrites(LTokens, LSet));
  end;
end;

{ ---- CHECK ---- }

type
  TCheckReader = record
  strict private
    FTokens: TTokens;
    FColumn: string;
    function IsColumn(AAt: Integer): Boolean;
    function Split(const ASpan: TSpan; const AWord: string): TSpans;
    function ReadList(const ASpan: TSpan; out AValues: TArray<TSqlLiteral>): Boolean;
    function ReadBehindColumn(const ASpan: TSpan; out AValues: TArray<TSqlLiteral>): Boolean;
    function ReadAtom(const ASpan: TSpan; out AValues: TArray<TSqlLiteral>): Boolean;
    function ReadAll(const ASpan: TSpan; out AValues: TArray<TSqlLiteral>): Boolean;
    function ReadAny(const ASpan: TSpan; out AValues: TArray<TSqlLiteral>): Boolean;
  public
    function Run(const ACheck, AColumn: string; out AValues: TArray<TSqlLiteral>): Boolean;
  end;

function TCheckReader.IsColumn(AAt: Integer): Boolean;
begin
  Result:= IsName(FTokens, AAt) and SameText(FTokens[AAt].Text, FColumn);
end;

{ The parts between AND or OR at the outer level. The AND of a BETWEEN is no border. nil for a text that is not understood. }
function TCheckReader.Split(const ASpan: TSpan; const AWord: string): TSpans;
begin
  Result:= nil;
  var LStart: Integer:= ASpan.First;
  var LAt: Integer:= ASpan.First;
  var LBetween: Boolean:= False;
  while LAt <= ASpan.Last do
  begin
    if IsMark(FTokens, LAt, OPEN_BRACKET) then
    begin
      LAt:= ClosingOf(FTokens, LAt);
      if (LAt < 0) or (LAt > ASpan.Last) then Exit(nil);
    end
    else if IsWord(FTokens, LAt, 'CASE') then Exit(nil)
    else if IsWord(FTokens, LAt, 'BETWEEN') then LBetween:= True
    else if LBetween and IsWord(FTokens, LAt, W_AND) then LBetween:= False
    else if IsWord(FTokens, LAt, AWord) then
    begin
      Result:= Result + [SpanOf(LStart, LAt - 1)];
      LStart:= LAt + 1;
    end;
    Inc(LAt);
  end;
  Result:= Result + [SpanOf(LStart, ASpan.Last)];
end;

{ The literals between the brackets of an IN. }
function TCheckReader.ReadList(const ASpan: TSpan; out AValues: TArray<TSqlLiteral>): Boolean;
begin
  AValues:= nil;
  for var LPart: TSpan in ListParts(FTokens, ASpan.First, ASpan.Last) do
  begin
    if LPart.First > LPart.Last then Exit(False);
    var LValue: TSqlLiteral:= LiteralAt(FTokens, LPart);
    if LValue.Kind = slkNull then Continue;
    if not (LValue.Kind in [slkText, slkNumber]) then Exit(False);
    AValues:= AValues + [LValue];
  end;
  Result:= AValues <> nil;
end;

{ What stands behind the column at the start of ASpan: IN (..), = x or IS NULL. }
function TCheckReader.ReadBehindColumn(const ASpan: TSpan; out AValues: TArray<TSqlLiteral>): Boolean;
begin
  AValues:= nil;
  if IsWord(FTokens, ASpan.First + 1, W_IN) and IsMark(FTokens, ASpan.First + 2, OPEN_BRACKET) and (ClosingOf(FTokens, ASpan.First + 2) = ASpan.Last) then
    Exit(ReadList(SpanOf(ASpan.First + IN_LIST_START, ASpan.Last - 1), AValues));
  if IsMark(FTokens, ASpan.First + 1, EQUALS) and (ASpan.Last >= ASpan.First + LAST_OF_THREE) then
    Exit(ReadList(SpanOf(ASpan.First + LAST_OF_THREE, ASpan.Last), AValues));
  Result:= IsWord(FTokens, ASpan.First + 1, W_IS) and (ASpan.Last = ASpan.First + LAST_OF_THREE) and IsWord(FTokens, ASpan.Last, W_NULL);
end;

{ COL IN (..), COL = x, x = COL, COL IS NULL, or a bracket around a whole condition. }
function TCheckReader.ReadAtom(const ASpan: TSpan; out AValues: TArray<TSqlLiteral>): Boolean;
begin
  AValues:= nil;
  if ASpan.First > ASpan.Last then Exit(False);
  if IsMark(FTokens, ASpan.First, OPEN_BRACKET) and (ClosingOf(FTokens, ASpan.First) = ASpan.Last) then
    Exit(ReadAny(SpanOf(ASpan.First + 1, ASpan.Last - 1), AValues));
  if IsColumn(ASpan.First) then Exit(ReadBehindColumn(ASpan, AValues));

  Result:= IsColumn(ASpan.Last) and IsMark(FTokens, ASpan.Last - 1, EQUALS) and ReadList(SpanOf(ASpan.First, ASpan.Last - LAST_OF_THREE), AValues);
end;

{ The values of ALeft that are in ARight, too; all of ALeft when a text and a number would have to be compared. }
function BothHold(const ALeft, ARight: TArray<TSqlLiteral>): TArray<TSqlLiteral>;
begin
  Result:= nil;
  for var LItem: TSqlLiteral in ALeft do
  begin
    var LFound: Boolean:= False;
    for var LOther: TSqlLiteral in ARight do
    begin
      if LItem.Kind <> LOther.Kind then Exit(ALeft);
      var LOne, LTwo: Double;
      if LItem.Text.TrimRight = LOther.Text.TrimRight then LFound:= True
      else if (LItem.Kind = slkNumber) and LiteralNumber(LItem, LOne) and LiteralNumber(LOther, LTwo) and SameValue(LOne, LTwo) then LFound:= True;
    end;
    if LFound then Result:= Result + [LItem];
  end;
end;

{ Conditions joined by AND: one list among them is enough, because the others only take values away. }
function TCheckReader.ReadAll(const ASpan: TSpan; out AValues: TArray<TSqlLiteral>): Boolean;
begin
  Result:= False;
  AValues:= nil;
  for var LPart: TSpan in Split(ASpan, W_AND) do
  begin
    var LValues: TArray<TSqlLiteral>;
    if not ReadAtom(LPart, LValues) then Continue;
    AValues:= if Result then BothHold(AValues, LValues) else LValues;
    Result:= True;
  end;
end;

{ Conditions joined by OR: each of them must be a list, because one that is not may accept anything. }
function TCheckReader.ReadAny(const ASpan: TSpan; out AValues: TArray<TSqlLiteral>): Boolean;
begin
  AValues:= nil;
  var LParts: TSpans:= Split(ASpan, W_OR);
  if LParts = nil then Exit(False);
  for var LPart: TSpan in LParts do
  begin
    var LValues: TArray<TSqlLiteral>;
    if not ReadAll(LPart, LValues) then
    begin
      AValues:= nil;
      Exit(False);
    end;
    AValues:= AValues + LValues;
  end;
  Result:= True;
end;

function TCheckReader.Run(const ACheck, AColumn: string; out AValues: TArray<TSqlLiteral>): Boolean;
begin
  AValues:= nil;
  FTokens:= TokensOf(ACheck);
  FColumn:= AColumn;
  var LFirst: Integer:= if IsWord(FTokens, 0, 'CHECK') then 1 else 0;
  { a CHECK that only allows NULL has an empty list: nothing worth a finding }
  Result:= (LFirst <= High(FTokens)) and ReadAny(SpanOf(LFirst, High(FTokens)), AValues) and (AValues <> nil);
end;

function CheckValues(const ACheck, AColumn: string; out AValues: TArray<TSqlLiteral>): Boolean;
begin
  var LReader: TCheckReader:= Default(TCheckReader);
  Result:= LReader.Run(ACheck, AColumn, AValues);
end;

end.
