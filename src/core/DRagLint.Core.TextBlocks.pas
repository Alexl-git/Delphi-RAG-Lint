unit DRagLint.Core.TextBlocks;

{ Delphi 12+ multi-line string literals (an odd run of three or more quotes that ends its line, closed by the same run first
  on a later line) for the checks that scan source TEXT with a lexer of their own. Such a lexer reads the opening run as an
  empty string and an unterminated one, ends that at the line break, and then takes the content of the literal for code:
  classes, directives, thread bodies and markers of an embedded SQL text or test fixture were reported as if the unit
  declared them, and one apostrophe in the content shifted every string after it. The lexers call HideTextBlocks first. }

interface

/// <summary>Replaces every multi-line string literal by an empty one-line literal and blanks, so a lexer that knows only
/// one-line strings reads no code in it.</summary>
/// <param name="AText">Source text from a point outside any comment or literal; any line ending.</param>
/// <returns>AText with the same length and the same line breaks. The opening run becomes two quotes and blanks, the content
/// and the closing run become blanks. Text without such a literal comes back unchanged.</returns>
/// <remarks>Pure. Runs of quotes in comments and in one-line strings open nothing. A literal that never closes is
/// blanked to the end of the text.</remarks>
function HideTextBlocks(const AText: string): string;

/// <summary>HideTextBlocks for source held as lines.</summary>
/// <param name="ALines">Consecutive source lines; the first one starts outside any comment or literal.</param>
/// <returns>As many lines as ALines, each with its own length.</returns>
/// <remarks>Pure.</remarks>
function HideTextBlockLines(const ALines: TArray<string>): TArray<string>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  ;

const
  QUOTE = '''';
  LF = #10;
  CR = #13;
  MIN_QUOTES = 3;
  EMPTY_LITERAL = 2;  { quotes of the empty literal that stays where a multi-line one opened }

type
  { One pass over the text; Text is changed in place, so every offset stays valid. }
  TBlockScan = record
    Text: string;
    function RunAt(AFrom: Integer): Integer;
    function LineEnd(AFrom: Integer): Integer;
    function Past(const ACloser: string; AFrom: Integer): Integer;
    function PastString(AFrom: Integer): Integer;
    function PastBlock(AFrom, AQuotes: Integer): Integer;
    procedure Blank(AFrom, ATo: Integer);
    procedure Run;
  end;

{ Number of consecutive quotes from AFrom on. }
function TBlockScan.RunAt(AFrom: Integer): Integer;
begin
  Result:= 0;
  while (AFrom + Result <= Length(Text)) and (Text[AFrom + Result] = QUOTE) do Inc(Result);
end;

{ The index of the first line-break character from AFrom on, or the length plus one. }
function TBlockScan.LineEnd(AFrom: Integer): Integer;
begin
  Result:= AFrom;
  while (Result <= Length(Text)) and not CharInSet(Text[Result], [CR, LF]) do Inc(Result);
end;

{ The index after the next ACloser from AFrom on, or the length plus one. }
function TBlockScan.Past(const ACloser: string; AFrom: Integer): Integer;
begin
  Result:= PosEx(ACloser, Text, AFrom);
  Result:= if Result = 0 then Length(Text) + 1 else Result + Length(ACloser);
end;

{ AFrom sits on the opening quote of a one-line string: the index after it. A doubled quote stays inside; the line end
  ends a string that is not closed. }
function TBlockScan.PastString(AFrom: Integer): Integer;
begin
  Result:= AFrom + 1;
  var Stop: Integer:= LineEnd(AFrom);
  while Result < Stop do
  begin
    if Text[Result] <> QUOTE then Inc(Result)
    else if RunAt(Result) = 1 then Exit(Result + 1)
    else Inc(Result, EMPTY_LITERAL);
  end;
  Result:= Stop;
end;

{ AFrom sits on a run of AQuotes quotes: the index after the closing run when it opens a multi-line string, else 0. }
function TBlockScan.PastBlock(AFrom, AQuotes: Integer): Integer;
begin
  Result:= 0;
  if (AQuotes < MIN_QUOTES) or not Odd(AQuotes) then Exit;
  var At: Integer:= AFrom + AQuotes;
  if Trim(Copy(Text, At, LineEnd(At) - At)) <> '' then Exit;
  At:= LineEnd(At);
  while At <= Length(Text) do
  begin
    while (At <= Length(Text)) and CharInSet(Text[At], [' ', #9, CR, LF]) do Inc(At);
    if RunAt(At) = AQuotes then Exit(At + AQuotes);
    At:= LineEnd(At);
  end;
  Result:= At;
end;

procedure TBlockScan.Blank(AFrom, ATo: Integer);
begin
  for var K: Integer:= AFrom to ATo do
    if not CharInSet(Text[K], [CR, LF]) then Text[K]:= ' ';
end;

procedure TBlockScan.Run;
begin
  var At: Integer:= 1;
  while At <= Length(Text) do
    case Text[At] of
      '{': At:= Past('}', At);
      '/': At:= if Copy(Text, At, 2) = '//' then LineEnd(At) else At + 1;
      '(': At:= if Copy(Text, At, 2) = '(*' then Past('*)', At + 2) else At + 1;
      QUOTE:
        begin
          var Next: Integer:= PastBlock(At, RunAt(At));
          if Next > 0 then Blank(At + EMPTY_LITERAL, Next - 1) else Next:= PastString(At);
          At:= Next;
        end;
    else
      Inc(At);
    end;
end;

function HideTextBlocks(const AText: string): string;
begin
  if not AText.Contains(StringOfChar(QUOTE, MIN_QUOTES)) then Exit(AText);
  var Scan: TBlockScan;
  Scan.Text:= AText;
  Scan.Run;
  Result:= Scan.Text;
end;

function HideTextBlockLines(const ALines: TArray<string>): TArray<string>;
begin
  var Whole: string:= string.Join(LF, ALines);
  var Hidden: string:= HideTextBlocks(Whole);
  Result:= if Hidden = Whole then ALines else Hidden.Split([LF]);  // dl:ok string-equality-comparison@e5bd -- REVIEWED 2026-12-24: "nothing hidden" means the same text to the letter
end;

end.
