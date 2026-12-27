unit DRagLint.V300.FormComment;

{ comment-in-form-file: a text form file holds a comment. The form file format has none: the build stops with "RLINK32: Error opening file"
  and the name of the form file, without a line. Delphi itself never writes one; a person or a tool does.

  Only `//`, a brace that does not begin binary data, and `(*` outside of a text count. The text of a `= { .. }` block is hexadecimal data. A template with {$IFDEF .. is
  no form file yet and is left alone. }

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
  System.StrUtils
  , System.RegularExpressions
  ;

const
  SEVERITY = 'error';
  FIRST_WORDS: array[0..2] of string = ('object', 'inherited', 'inline');
  RE_TEXT = '''[^'']*''';
  RE_COMMENT = '//|\{|\(\*';
  TEMPLATE_MARK = '{$IF';
  RE_BINARY = '=\s*\{';
  BINARY_END = '}';
  MSG = 'A form file cannot hold a comment: the build stops with "RLINK32: Error opening file", and the form cannot be opened. %d line(s) of this file ' +
    'have one. Remove it, and write the note into the unit';

{ ALine without the content of its texts and without binary data; every character keeps its column. }
function CodeOf(const ALine: string; var AIsBinary: Boolean): string;
begin
  Result:= TRegEx.Replace(ALine, RE_TEXT, function(const AMatch: TMatch): string begin Result:= StringOfChar('_', AMatch.Length); end);
  var LFrom: Integer:= 0;
  if not AIsBinary then
  begin
    var LStart: TMatch:= TRegEx.Match(Result, RE_BINARY);
    if not LStart.Success then Exit;
    LFrom:= LStart.Index + LStart.Length - 2;
  end;
  var LEnd: Integer:= Result.IndexOf(BINARY_END, LFrom);
  AIsBinary:= LEnd < 0;
  if AIsBinary then LEnd:= Result.Length - 1;
  Result:= Result.Substring(0, LFrom) + StringOfChar('_', LEnd - LFrom + 1) + Result.Substring(LEnd + 1);
end;

function FormComments(const AFile: string; const ABytes: TBytes): TArray<TLintFinding>;
begin
  Result:= nil;
  var LText: string:= TEncoding.ANSI.GetString(ABytes);
  if not MatchText(TRegEx.Match(LText, '[A-Za-z]\w*').Value, FIRST_WORDS) or LText.Contains(#0) or ContainsText(LText, TEMPLATE_MARK) then Exit;
  var LFinding: TLintFinding:= Default(TLintFinding);
  var LIsBinary: Boolean:= False;
  var LCount: Integer:= 0;
  var LLines: TArray<string>:= LText.Split([#10]);
  for var I: Integer:= 0 to High(LLines) do
  begin
    var LFound: TMatch:= TRegEx.Match(CodeOf(LLines[I], LIsBinary), RE_COMMENT);
    if not LFound.Success then Continue;
    Inc(LCount);
    if LCount > 1 then Continue;
    LFinding.StartLine:= I + 1;
    LFinding.EndLine:= I + 1;
    LFinding.StartCol:= LFound.Index;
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
