unit DRagLint.V300.CodePageText;

{ non-ascii-literal-in-ansi-file: a string literal with a character outside ASCII, in a unit that is neither marked as Unicode nor UTF-8
  text. The compiler reads such a file with the code page of the computer it runs on: on another computer the text becomes another one.
  UTF-8 text without the mark is wrong on nearly every computer and belongs to source-utf8-without-bom.

  Comments do not matter. One finding per file, on the first such literal, with their number. }

interface

uses
  System.SysUtils
  , DRagLint.Core.Model
  ;

const
  /// <summary>Rule id: the value of a literal depends on the code page of the compiling computer.</summary>
  RULE_CODE_PAGE_TEXT = 'non-ascii-literal-in-ansi-file';

/// <summary>Finds text literals of a file without a byte order mark that depend on the code page.</summary>
/// <param name="AFile">Path for the finding.</param>
/// <param name="ABytes">The file as it is on disk.</param>
/// <returns>At most one finding; nil for a file with a mark, for ASCII, for UTF-8, and when the project gives the compiler the code page
/// (DCC_CodePage, --codepage): then every computer reads the same text.</returns>
function CodePageLiterals(const AFile: string; const ABytes: TBytes): TArray<TLintFinding>;

implementation

uses
  DRagLint.Core.Encoding
  , DRagLint.Core.SourcePages
  ;

const
  SEVERITY = 'warning';
  LAST_ASCII = $7F;
  UTF16_LE = $FF;
  UTF16_BE = $FE;
  UTF8_MARK = $EF;
  LINE_FEED = 10;
  SHOWN_CHARS = 60;
  CUT_MARK = '..';
  MSG = 'The text %s has a character outside ASCII, and the file has no byte order mark: its value depends on the code page of the computer ' +
    'that compiles (%d such texts in this file). Save the file as UTF-8 with a byte order mark, or write the character as #number';

type
  TLiteral = record
    Start, Stop, Line, LineStart: Integer;
  end;

function IsUtf8(const ABytes: TBytes): Boolean;
begin
  Result:= TEncoding.UTF8.IsBufferValid(ABytes);
end;

{ The literals with a byte above ASCII, outside comments. }
function LiteralsOf(const ABytes: TBytes): TArray<TLiteral>;
var
  LIndex, LLine, LLineStart: Integer;

  function At(AOffset: Integer): AnsiChar;
  begin
    Result:= if LIndex + AOffset < Length(ABytes) then AnsiChar(ABytes[LIndex + AOffset]) else AnsiChar(#0);
  end;

  procedure Step;
  begin
    if ABytes[LIndex] = LINE_FEED then
    begin
      Inc(LLine);
      LLineStart:= LIndex + 1;
    end;
    Inc(LIndex);
  end;

  procedure SkipTo(AEnd, ASecond: AnsiChar);
  begin
    while (LIndex < Length(ABytes)) and not ((At(0) = AEnd) and ((ASecond = #0) or (At(1) = ASecond))) do Step;
    if (ASecond <> #0) and (LIndex < Length(ABytes)) then Step;
    if LIndex < Length(ABytes) then Step;
  end;

  procedure ReadLiteral;
  begin
    var LLiteral: TLiteral;
    LLiteral.Start:= LIndex;
    LLiteral.Line:= LLine;
    LLiteral.LineStart:= LLineStart;
    var LIsWide: Boolean:= False;
    Step;
    while (LIndex < Length(ABytes)) and not CharInSet(At(0), ['''', #10, #13]) do
    begin
      LIsWide:= LIsWide or (ABytes[LIndex] > LAST_ASCII);
      Step;
    end;
    if At(0) = '''' then Step;
    LLiteral.Stop:= LIndex;
    if LIsWide then Result:= Result + [LLiteral];
  end;

begin
  Result:= nil;
  LIndex:= 0;
  LLine:= 1;
  LLineStart:= 0;
  while LIndex < Length(ABytes) do
    case At(0) of
      '''': ReadLiteral;
      '{': SkipTo('}', #0);
      '(': if At(1) = '*' then
        begin
          Step;
          Step;
          SkipTo('*', ')');
        end
        else Step;
      '/': if At(1) = '/' then SkipTo(#10, #0) else Step;
    else
      Step;
    end;
end;

function CodePageLiterals(const AFile: string; const ABytes: TBytes): TArray<TLintFinding>;
begin
  Result:= nil;
  if (Length(ABytes) = 0) or (ABytes[0] in [UTF8_MARK, UTF16_LE, UTF16_BE]) or IsUtf8(ABytes) then Exit;
  if TSourcePages.DeclaredFor(AFile).Origin in [spoProject, spoCfg] then Exit;
  var LLiterals: TArray<TLiteral>:= LiteralsOf(ABytes);
  if LLiterals = nil then Exit;
  var LFirst: TLiteral:= LLiterals[0];
  var LFinding: TLintFinding:= Default(TLintFinding);
  LFinding.RuleId:= RULE_CODE_PAGE_TEXT;
  LFinding.Severity:= SEVERITY;
  LFinding.FilePath:= AFile;
  LFinding.StartLine:= LFirst.Line;
  LFinding.EndLine:= LFirst.Line;
  LFinding.StartCol:= LFirst.Start - LFirst.LineStart + 1;
  LFinding.EndCol:= LFirst.Stop - LFirst.LineStart + 1;
  var LText: string:= TSourcePage.OfFile(AFile, ABytes, spfEdit).Encoding.GetString(ABytes, LFirst.Start, LFirst.Stop - LFirst.Start);
  if LText.Length > SHOWN_CHARS then LText:= LText.Substring(0, SHOWN_CHARS) + CUT_MARK;
  LFinding.Message:= Format(MSG, [LText, Length(LLiterals)]);
  Result:= [LFinding];
end;

end.
