unit DRagLint.Core.CodeTokens;

{ MSG312: says whether two texts of a unit are the same program to the compiler. An edit that passes cannot break a build,
  so it may be written where no compiler can look at it. }

interface

/// <summary>True when two texts of a Delphi unit hold the same code: they differ in white space, in comments and in the letter
/// case outside string literals only.</summary>
/// <param name="pOld">The text before the edit.</param>
/// <param name="pNew">The text after it.</param>
/// <returns>False as soon as one token differs. A compiler directive counts as code, whatever its comment form.</returns>
/// <remarks>Pure. An open comment or string reaches to the end of the text.</remarks>
function SameCode(const pOld, pNew: string): Boolean;

/// <summary>A name as the source writes it, for a message; the rules keep names in lower case to compare them.</summary>
/// <param name="pCode">The code that holds the name.</param>
/// <param name="pName">The name in any letter case.</param>
/// <returns>The first word of pCode that is this name; pName when there is none.</returns>
function SpellingIn(const pCode, pName: string): string;

/// <summary>A message whose first name in double quotes is spelled as the code spells it.</summary>
/// <param name="pMessage">The message, e.g. one that starts with: Object "list" may be leaked.</param>
/// <param name="pCode">The line of the finding.</param>
/// <returns>The message; unchanged without such a name, or when the code does not hold it.</returns>
function NameAsWritten(const pMessage, pCode: string): string;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Character;

const
  QUOTE       = '''';
  TEXT_BLOCK  = 3; { this many quotes at the end of a line open a string of several lines }
  PAIR_LENGTH = 2;
  { with a space between the signs these are other code }
  PAIRS: array[0..4] of string = (':=', '<=', '>=', '<>', '..');

type
  { Reads one text once, from the front. }
  TCodeReader = record
  strict private
    FText: string;
    FAt: Integer;
    FWordAt: Integer;
    function Starts(const pWhat: string): Boolean;
    function UpTo(const pEnd: string; pFrom: Integer): string;
    function StringToken: string;
    function PassedComment(out pDirective: string): Boolean;
  public
    constructor Create(const pText: string);
    { The next token of the code, '' at the end. A word comes in lower case. }
    function Next: string;
    { The word Next answered last, in the letter case of the text. }
    function LastAsWritten: string;
  end;

constructor TCodeReader.Create(const pText: string);
begin
  FText:= pText;
  FAt:= 1;
  FWordAt:= 1;
end;

function TCodeReader.LastAsWritten: string;
begin
  Result:= Copy(FText, FWordAt, FAt - FWordAt);
end;

function TCodeReader.Starts(const pWhat: string): Boolean;
begin
  Result:= Copy(FText, FAt, Length(pWhat)) = pWhat;
end;

{ The text from here to the end of pEnd, looked for from pFrom on; everything when it is not there. Moves on. }
function TCodeReader.UpTo(const pEnd: string; pFrom: Integer): string;
begin
  var Stop: Integer:= Pos(pEnd, FText, pFrom);
  var After: Integer:= if Stop = 0 then Length(FText) + 1 else Stop + Length(pEnd);
  Result:= Copy(FText, FAt, After - FAt);
  FAt:= After;
end;

function TCodeReader.StringToken: string;
begin
  var Quotes: Integer:= 0;
  while (FAt + Quotes <= Length(FText)) and (FText[FAt + Quotes] = QUOTE) do Inc(Quotes);
  var Behind: Integer:= FAt + Quotes;
  while (Behind <= Length(FText)) and CharInSet(FText[Behind], [' ', #9]) do Inc(Behind);
  var OpensBlock: Boolean:= (Quotes >= TEXT_BLOCK) and Odd(Quotes) and ((Behind > Length(FText)) or CharInSet(FText[Behind], [#13, #10]));
  if OpensBlock then Exit(UpTo(StringOfChar(QUOTE, Quotes), FAt + Quotes));
  { an ordinary string ends at its quote; a doubled quote reads as two strings side by side, the same on both sides }
  var LineEnd: Integer:= FAt + 1;
  while (LineEnd <= Length(FText)) and not CharInSet(FText[LineEnd], [QUOTE, #13, #10]) do Inc(LineEnd);
  Result:= Copy(FText, FAt, LineEnd - FAt + 1);
  FAt:= LineEnd + 1;
end;

{ True when a comment stood here; pDirective is its text when the compiler obeys it. }
function TCodeReader.PassedComment(out pDirective: string): Boolean;
begin
  pDirective:= '';
  if Starts('//') then
  begin
    UpTo(#10, FAt);
    Exit(True);
  end;
  var Opening: string:= if Starts('{') then '{' else '(*';
  Result:= Starts(Opening);
  if not Result then Exit;
  var Body: Integer:= FAt + Length(Opening);
  var Obeyed: Boolean:= Copy(FText, Body, 1) = '$';
  var Whole: string:= UpTo(if Opening = '{' then '}' else '*)', Body);
  if Obeyed then pDirective:= Whole;
end;

function TCodeReader.Next: string;
begin
  while FAt <= Length(FText) do
  begin
    if FText[FAt] <= ' ' then
    begin
      Inc(FAt);
      Continue;
    end;
    var Directive: string;
    if PassedComment(Directive) then
    begin
      if Directive <> '' then Exit(Directive);
      Continue;
    end;
    if FText[FAt] = QUOTE then Exit(StringToken);
    var Stop: Integer:= FAt;
    while (Stop <= Length(FText)) and (FText[Stop].IsLetterOrDigit or (FText[Stop] = '_')) do Inc(Stop);
    if Stop = FAt then Stop:= FAt + (if MatchStr(Copy(FText, FAt, PAIR_LENGTH), PAIRS) then PAIR_LENGTH else 1);
    Result:= LowerCase(Copy(FText, FAt, Stop - FAt));
    FWordAt:= FAt;
    FAt:= Stop;
    Exit;
  end;
  Result:= '';
end;

function SpellingIn(const pCode, pName: string): string;
begin
  var Reader: TCodeReader:= TCodeReader.Create(pCode);
  repeat
    Result:= Reader.Next;
    if SameText(Result, pName) then Exit(Reader.LastAsWritten);
  until Result = '';
  Result:= pName;
  { a name of several words, as in Self.Items }
  var At: Integer:= Pos(LowerCase(pName), LowerCase(pCode));
  if (At > 0) and pName.Contains('.') then Result:= Copy(pCode, At, Length(pName));
end;

function NameAsWritten(const pMessage, pCode: string): string;
begin
  Result:= pMessage;
  var Start: Integer:= Pos('"', pMessage) + 1;
  if Start = 1 then Exit;
  var Stop: Integer:= Pos('"', pMessage, Start);
  if Stop <= Start then Exit;
  Result:= Copy(pMessage, 1, Start - 1) + SpellingIn(pCode, Copy(pMessage, Start, Stop - Start)) + Copy(pMessage, Stop, MaxInt);
end;

function SameCode(const pOld, pNew: string): Boolean;
begin
  var Old: TCodeReader:= TCodeReader.Create(pOld);
  var New: TCodeReader:= TCodeReader.Create(pNew);
  repeat
    var Token: string:= Old.Next;
    if Token <> New.Next then Exit(False);
    if Token = '' then Exit(True);
  until False;
end;

end.
