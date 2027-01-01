unit DRagLint.Lint.CommentBlock;

{ 2.8. commented-out-code asks only how a comment begins and ends. Before a block of several lines is deleted, every line has to
  be code: a note, a licence or a doc comment between two statements is text a person wrote. What is not recognised stays. }

interface

uses
  System.Classes,
  DRagLint.Core.Model;

/// <summary>Is a comment of several lines nothing but parked statements?</summary>
/// <param name="pFinding">A commented-out-code finding; its span is the whole comment.</param>
/// <param name="pLines">The lines of the file.</param>
/// <returns>False for a comment of one line, and as soon as one line is not plainly a statement: prose, a licence, a conditional or
/// another comment inside, a dl:ok marker, code beside the comment. False also for a doc comment: one opened with a doc mark, or one
/// before a declaration.</returns>
/// <remarks>Never raises; a span outside the file answers False.</remarks>
function IsParkedCodeBlock(const pFinding: TLintFinding; pLines: TStrings): Boolean;

/// <summary>Why the fix of a commented-out-code finding is only possible.</summary>
/// <param name="pFinding">The finding.</param>
/// <param name="pLines">The lines of the file.</param>
/// <returns>'' for a comment of one line, and for a block the fixer declines anyway; else the reason, worded to follow a colon.</returns>
function WhyBlockIsKept(const pFinding: TLintFinding; pLines: TStrings): string;

/// <summary>Is a // comment one line of a longer comment whose other lines would stay?</summary>
/// <param name="pFinding">A commented-out-code finding.</param>
/// <param name="pLines">The lines of the file.</param>
/// <returns>True when // comments without code stand on the rows directly above or below, and not every line of that run is a finished
/// statement of its own. Deleting the line then tears a hole: `// begin`, `// X := 1;`, `// end`, or a note and the call it speaks
/// of. False for a comment behind code and for one in { } or (* *).</returns>
function IsLineOfLongerComment(const pFinding: TLintFinding; pLines: TStrings): Boolean;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.RegularExpressions, DRagLint.Core.NameRegEx;

const
  DOC_OPENERS: array[0..3] of string = ('{*', '{!', '(**', '(*!');
  FORBIDDEN_RE = '[{}]|\(\*|\*\)|//|dl:ok|copyright|licen[cs]e|all rights';
  LITERAL_RE = '''(?:[^'']|'''')*''';
  { what a doc comment stands before: a heading, a type, a field or parameter, an attribute }
  DECLARATION_RE = '^\s*(\[|(class\s+)?(procedure|function|constructor|destructor|property|operator|type|var|const|threadvar|' +
    'resourcestring|unit|program|library|package|interface|implementation|private|protected|public|published|strict)\b|' +
    '\w+(\s*<[^>]*>)?\s*=|\w+(\s*,\s*\w+)*\s*:[^=])';
  { a statement: a call, an assignment or a jump, or a structure word with what belongs to it }
  STATEMENT_RE = '^(inherited\b.*;|(exit|break|continue|raise)\b.*;|(var|const)\s+\w+\s*(:[^=]+)?:?=.*|@?\w+(\.\w+)*\s*(:=|\(|\[|\^|;).*|' +
    '(end\s+)?else\b.*|if\b.*|for\b.*\b(in|to|downto)\b.*|while\b.*|with\b.*\bdo\b.*|case\b.*\bof|until\b.*;|end;?|' +
    'begin|try|repeat|finally|except)$';
  { a line may stop here; anything else has to be a finished statement or stand inside parentheses }
  LINE_END_RE = '(;|\b(begin|then|do|else|of|try|finally|except|repeat|end))$';
  { the last statement before one of these needs no semicolon }
  CLOSING_RE = '^(else|end|until|finally|except)\b';
  { two words side by side are prose unless one of them is one of these }
  WORD_PAIR_RE = '\b([A-Za-z_]\w*)\s+(?=([A-Za-z_]\w*))';
  JOINING_WORDS: array[0..19] of string = ('and', 'or', 'xor', 'not', 'div', 'mod', 'shl', 'shr', 'in', 'is', 'as', 'then', 'do', 'to', 'downto',
    'of', 'else', 'nil', 'at', 'on');
  LEADING_WORDS: array[0..12] of string = ('if', 'for', 'while', 'with', 'case', 'until', 'raise', 'inherited', 'var', 'const', 'end', 'then', 'else');
  WHY = 'a comment of several lines may be kept on purpose';

function IsProse(const pLine: string): Boolean;
begin
  Result:= False;
  for var M: TMatch in TRegEx.Matches(pLine, WORD_PAIR_RE) do
    if not (MatchText(M.Groups[1].Value, JOINING_WORDS) or MatchText(M.Groups[1].Value, LEADING_WORDS) or MatchText(M.Groups[2].Value, JOINING_WORDS)) then
      Exit(True);
end;

{ Every line a statement or the rest of one inside parentheses. }
function LinesAreCode(const pText: string): Boolean;
begin
  Result:= False;
  var Literal: TRegEx:= TRegEx.Create(LITERAL_RE);
  var Closing: TRegEx:= TRegEx.Create(CLOSING_RE, [roIgnoreCase]);
  var Statement: TRegEx:= TRegEx.Create(STATEMENT_RE, [roIgnoreCase]);
  var LineEnd: TRegEx:= TRegEx.Create(LINE_END_RE, [roIgnoreCase]);
  var Depth: Integer:= 0;
  var IsOpen: Boolean:= False; { the last line is a statement without its semicolon }
  for var Raw: string in pText.Replace(#13, '').Split([#10]) do
  begin
    var Line: string:= Trim(Literal.Replace(Raw, '0'));
    if Line = '' then
      Continue;
    if IsOpen and not Closing.IsMatch(Line) then
      Exit;
    if Line.Contains('''') or IsProse(Line) or ((Depth = 0) and not Statement.IsMatch(Line)) then
      Exit;
    Inc(Depth, Line.CountChar('(') + Line.CountChar('[') - Line.CountChar(')') - Line.CountChar(']'));
    if Depth < 0 then
      Exit;
    IsOpen:= (Depth = 0) and not LineEnd.IsMatch(Line);
  end;
  Result:= (Depth = 0) and not IsOpen;
end;

function IsBeforeDeclaration(pLines: TStrings; pAfter: Integer): Boolean;
begin
  var I: Integer:= pAfter;
  while (I < pLines.Count) and (Trim(pLines[I]) = '') do
    Inc(I);
  Result:= (I < pLines.Count) and TRegEx.IsMatch(pLines[I], DECLARATION_RE, [roIgnoreCase]);
end;

function IsParkedCodeBlock(const pFinding: TLintFinding; pLines: TStrings): Boolean;
begin
  Result:= False;
  if (pFinding.StartLine < 1) or (pFinding.EndLine <= pFinding.StartLine) or (pFinding.EndLine > pLines.Count) then
    Exit;
  if (Trim(Copy(pLines[pFinding.StartLine - 1], 1, pFinding.StartCol - 1)) <> '') or (Trim(Copy(pLines[pFinding.EndLine - 1], pFinding.EndCol, MaxInt)) <> '') then
    Exit;
  var Parts: TArray<string>:= [Copy(pLines[pFinding.StartLine - 1], pFinding.StartCol, MaxInt)];
  for var I: Integer:= pFinding.StartLine to pFinding.EndLine - 2 do
    Parts:= Parts + [pLines[I]];
  var Text: string:= Trim(string.Join(#10, Parts + [Copy(pLines[pFinding.EndLine - 1], 1, pFinding.EndCol - 1)]));
  if StartsStr('{', Text) and EndsStr('}', Text) then
    Text:= if StartsText(DOC_OPENERS[0], Text) or StartsText(DOC_OPENERS[1], Text) then '' else Text.Substring(1, Text.Length - Length('{}'))
  else if StartsStr('(*', Text) and EndsStr('*)', Text) then
    Text:= if StartsText(DOC_OPENERS[2], Text) or StartsText(DOC_OPENERS[3], Text) then '' else Text.Substring(Length('(*'), Text.Length - Length('(**)'))
  else
    Exit;
  Result:= (Trim(Text) <> '') and not TRegEx.IsMatch(Text, FORBIDDEN_RE, [roIgnoreCase]) and not IsBeforeDeclaration(pLines, pFinding.EndLine)
    and LinesAreCode(Text);
end;

function IsLineOfLongerComment(const pFinding: TLintFinding; pLines: TStrings): Boolean;
const
  LINE_COMMENT_RE = '^\s*//(?!/)';
  { an assignment or a call, as the rule itself reports them line by line }
  WHOLE_RE = '^\s*//\s*[A-Za-z_][\w.\[\]]*(\s*:=.+|\(.*\)\s*);\s*$';

  function IsLineComment(pLine: Integer): Boolean;
  begin
    Result:= InRange(pLine, 1, pLines.Count) and TRegEx.IsMatch(pLines[pLine - 1], LINE_COMMENT_RE);
  end;

begin
  Result:= False;
  if (pFinding.StartLine <> pFinding.EndLine) or not IsLineComment(pFinding.StartLine) then
    Exit;
  var First: Integer:= pFinding.StartLine;
  while IsLineComment(First - 1) do
    Dec(First);
  var Last: Integer:= pFinding.StartLine;
  while IsLineComment(Last + 1) do
    Inc(Last);
  var Whole: TRegEx:= TRegEx.Create(WHOLE_RE);
  for var Line: Integer:= First to Last do
    if (First < Last) and not Whole.IsMatch(pLines[Line - 1]) then
      Exit(True);
end;

function WhyBlockIsKept(const pFinding: TLintFinding; pLines: TStrings): string;
begin
  Result:= if IsParkedCodeBlock(pFinding, pLines) then WHY else '';
end;

end.