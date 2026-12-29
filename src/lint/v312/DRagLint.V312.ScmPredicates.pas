unit DRagLint.V312.ScmPredicates;

/// <summary>Reads the predicates of a tree-sitter query from its text, without compiling the query.</summary>
/// <remarks>Compiling the queries of the rules is three quarters of a run over one small unit. Most rules can only match a file that
/// holds one of a few words, and those words stand in the predicates. Any thread.</remarks>

interface

type
  /// <summary>One predicate of a query, as the compiled query would give it.</summary>
  TScmPredicate = record
    /// <summary>Which pattern of the file it belongs to, from 0.</summary>
    Pattern: Integer;
    /// <summary>The name without '#', then the arguments; '' stands for a capture.</summary>
    Args: TArray<string>;
    /// <summary>For each entry of Args: is it a capture?</summary>
    IsCapture: TArray<Boolean>;
  end;

/// <summary>Finds the patterns and the predicates of a query.</summary>
/// <param name="AText">The text of the .scm file.</param>
/// <param name="APatterns">The number of patterns.</param>
/// <param name="APredicates">The predicates in the order of the text.</param>
/// <returns>False when the text is not balanced: nothing is known then and the query has to be compiled.</returns>
function ReadScmPredicates(const AText: string; out APatterns: Integer; out APredicates: TArray<TScmPredicate>): Boolean;

implementation

uses
  System.SysUtils;

type
  { Walks over the text once. A string and a comment are taken whole, so a bracket in them counts nothing. }
  TReader = record
  strict private
    FText: string;
    FPos: Integer;
    FFailed: Boolean;
    function Peek: Char;
    procedure SkipBlanks;
    function TakeString: string;
    function TakeWord: string;
    procedure TakeGroup(APattern: Integer);
    procedure TakePredicate(APattern: Integer);
  public
    Patterns: Integer;
    Predicates: TArray<TScmPredicate>;
    function Read(const AText: string): Boolean;
  end;

const
  END_OF_TEXT = #0;
  QUOTE = '"';
  ESCAPE = '\';
  CAPTURE = '@';
  PREDICATE = '#';
  COMMENT = ';';
  OPENING = ['(', '['];
  CLOSING = [')', ']'];
  BLANKS = [#9, #10, #13, ' '];

function TReader.Peek: Char;
begin
  Result:= if FPos <= Length(FText) then FText[FPos] else END_OF_TEXT;
end;

procedure TReader.SkipBlanks;
begin
  while CharInSet(Peek, BLANKS + [COMMENT]) do
    if Peek = COMMENT then
      while not CharInSet(Peek, [#10, END_OF_TEXT]) do Inc(FPos)
    else
      Inc(FPos);
end;

{ The string at the quote, its escapes resolved as tree-sitter does: a letter without a meaning stands for itself. }
function TReader.TakeString: string;
begin
  Result:= '';
  Inc(FPos);
  while not CharInSet(Peek, [QUOTE, #10, END_OF_TEXT]) do
  begin
    var Ch: Char:= Peek;
    if Ch = ESCAPE then
    begin
      Inc(FPos);
      Ch:= Peek;
      case Ch of
        'n': Ch:= #10;
        'r': Ch:= #13;
        't': Ch:= #9;
        '0', END_OF_TEXT: FFailed:= True;
      end;
    end;
    Result:= Result + Ch;  // dl:ok concat-in-loop@60cd -- a few dozen characters
    Inc(FPos);
  end;
  if Peek = QUOTE then Inc(FPos) else FFailed:= True;
end;

function TReader.TakeWord: string;
begin
  var Start:= FPos;
  while not CharInSet(Peek, BLANKS + OPENING + CLOSING + [QUOTE, COMMENT, END_OF_TEXT]) do Inc(FPos);
  Result:= Copy(FText, Start, FPos - Start);
end;

{ The predicate at '#', to its closing bracket. }
procedure TReader.TakePredicate(APattern: Integer);
begin
  var Found:= Default(TScmPredicate);
  Found.Pattern:= APattern;
  Inc(FPos);
  repeat  // dl:ok loop-control-flag@8cb1 -- FFailed is the state of the reader; every level stops at it
    var IsCapture:= Peek = CAPTURE;
    if CharInSet(Peek, OPENING + [END_OF_TEXT]) then
    begin
      FFailed:= True;
      Exit;
    end;
    var Value:= if Peek = QUOTE then TakeString else TakeWord;
    Found.Args:= Found.Args + [if IsCapture then '' else Value];
    Found.IsCapture:= Found.IsCapture + [IsCapture];
    SkipBlanks;
  until FFailed or CharInSet(Peek, CLOSING);
  Predicates:= Predicates + [Found];
end;

{ One bracket with all in it. }
procedure TReader.TakeGroup(APattern: Integer);
begin
  var Closer: Char:= if Peek = '(' then ')' else ']';
  Inc(FPos);
  SkipBlanks;
  if Peek = PREDICATE then TakePredicate(APattern);
  while not FFailed and not CharInSet(Peek, CLOSING + [END_OF_TEXT]) do
  begin
    if CharInSet(Peek, OPENING) then TakeGroup(APattern)
    else if Peek = QUOTE then TakeString
    else TakeWord;
    SkipBlanks;
  end;
  if Peek = Closer then Inc(FPos) else FFailed:= True;
end;

function TReader.Read(const AText: string): Boolean;
begin
  FText:= AText;
  FPos:= 1;
  FFailed:= False;
  Patterns:= 0;
  Predicates:= nil;
  SkipBlanks;
  while not FFailed and (Peek <> END_OF_TEXT) do
  begin
    if CharInSet(Peek, OPENING) then
    begin
      TakeGroup(Patterns);
      Inc(Patterns);
    end
    else if not CharInSet(TakeWord.Chars[0], [CAPTURE, '+', '*', '?']) then FFailed:= True; { only the name of a pattern stands outside }
    SkipBlanks;
  end;
  Result:= not FFailed;
end;

function ReadScmPredicates(const AText: string; out APatterns: Integer; out APredicates: TArray<TScmPredicate>): Boolean;
begin
  var Reader: TReader;
  Result:= Reader.Read(AText);
  APatterns:= Reader.Patterns;
  APredicates:= Reader.Predicates;
end;

end.
