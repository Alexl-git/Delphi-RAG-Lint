unit DRagLint.V300.FormComment;

{ comment-in-form-file: a text form file holds a comment. The form file format has none: the build stops with "RLINK32: Error opening file"
  and the name of the form file, without a line. Delphi itself never writes one; a person or a tool does.

  Outside of a text count: two slashes, an opening brace, and a parenthesis with a star. The block of binary data behind an equals sign
  is hexadecimal data and no comment. A file with a conditional directive in it is a template, no form file yet, and is left alone. }

interface

uses
  System.SysUtils
  , DRagLint.Core.Model
  ;

const
  /// <summary>Rule id: a comment in a text form file.</summary>
  RULE_FORM_COMMENT = 'comment-in-form-file';

/// <summary>Finds the comments of a text form file.</summary>
/// <param name="AFile">Path for the finding.</param>
/// <param name="ABytes">The file as it is on disk.</param>
/// <returns>At most one finding, on the first comment; nil for a binary form file.</returns>
function FormComments(const AFile: string; const ABytes: TBytes): TArray<TLintFinding>;

implementation

uses
  DRagLint.Core.Encoding,
  System.StrUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  ;

const
  SEVERITY = 'error';
  RE_OBJECT = '^\s*(?:object|inherited|inline)\s+\w+';
  TEMPLATE_MARK = '{$IF';
  LINE_END = #10;
  QUOTE = '''';
  MSG = 'A form file cannot hold a comment: the build stops with "RLINK32: Error opening file", and the form cannot be opened. %d line(s) of this file ' +
    'have one. Remove it, and write the note into the unit';

{ Position of the first comment of a line; 0 = none. Texts and binary data are stepped over; binary data may go on in the next lines. One pass
  over the characters: a form file can have a million lines. }
function CommentIn(const ALine: string; var AIsBinary: Boolean): Integer;
begin
  Result:= 0;
  var LBefore: Char:= #0;  { the last character that is no blank }
  var I: Integer:= 1;
  while I <= Length(ALine) do
  begin
    var LChar: Char:= ALine[I];
    var LNext: Char:= if I < Length(ALine) then ALine[I + 1] else #0;
    if AIsBinary then AIsBinary:= LChar <> '}'
    else if LChar = QUOTE then
    begin
      var LClose: Integer:= Pos(QUOTE, ALine, I + 1);
      if LClose > 0 then I:= LClose;
    end
    else if (LChar = '{') and (LBefore = '=') then AIsBinary:= True
    else if (LChar = '{') or ((LChar = '/') and (LNext = '/')) or ((LChar = '(') and (LNext = '*')) then Exit(I);
    if LChar > ' ' then LBefore:= LChar;
    Inc(I);
  end;
end;

function FormComments(const AFile: string; const ABytes: TBytes): TArray<TLintFinding>;
begin
  Result:= nil;
  var LText: string:= TSourcePage.ByteText(ABytes);
  if not TRegEx.IsMatch(LText, RE_OBJECT, [roIgnoreCase, roMultiLine]) or LText.Contains(#0) or ContainsText(LText, TEMPLATE_MARK) then Exit;
  var LFinding: TLintFinding:= Default(TLintFinding);
  var LIsBinary: Boolean:= False;
  var LCount: Integer:= 0;
  var LLines: TArray<string>:= LText.Split([LINE_END]);
  for var I: Integer:= 0 to High(LLines) do
  begin
    var LFound: Integer:= CommentIn(LLines[I], LIsBinary);
    if LFound = 0 then Continue;
    Inc(LCount);
    if LCount > 1 then Continue;
    LFinding.StartLine:= I + 1;
    LFinding.EndLine:= I + 1;
    LFinding.StartCol:= LFound;
    LFinding.EndCol:= LLines[I].TrimRight.Length + 1;
  end;
  if LCount = 0 then Exit;
  LFinding.RuleId:= RULE_FORM_COMMENT;
  LFinding.Severity:= SEVERITY;
  LFinding.FilePath:= AFile;
  LFinding.Message:= Format(MSG, [LCount]);
  Result:= [LFinding];
end;

end.
