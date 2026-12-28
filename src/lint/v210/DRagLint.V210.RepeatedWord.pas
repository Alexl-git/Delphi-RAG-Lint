unit DRagLint.V210.RepeatedWord;

{ "the the" in a comment or in a text the user reads. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: a small word written twice in a row.</summary>
  RULE_REPEATED_WORD = 'repeated-word';

/// <summary>Finds a small English word that is written twice in a row in a comment or a string literal.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per repetition, on the line of the first word. Only words that never stand twice in correct text
/// are read ("that that" and "had had" are silent), one or two blanks or one line break apart; the second in lower case.</returns>
function CheckRepeatedWord(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , TreeSitter
  ;

const
  { The line break form is not read behind a // inside a block: that is code commented out. }
  WORD_TWICE = '(?<![\w''"\-.<])(the|an|of|to|and|or|for|with|by|at|be|as|it|if|are|was|this|from|not|will|when|which|can|we|you)' +
    '(?:[ \t]{1,2}|[ \t]*\r?\n[ \t]*)(\1)(?![\w''"\-.>(:=/])';
  MSG_TWICE = 'The word "%s" is written twice';

var
  GTwice: TRegEx;

{ The text between the last line break and the position AIndex, 1-based. }
function LineBefore(const AText: string; AIndex: Integer): string;
begin
  Result:= Copy(AText, 1, AIndex - 1);
  Result:= Copy(Result, Result.LastIndexOf(#10) + 2);
end;

function CheckRepeatedWord(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  for var LKind: string in ['comment', 'literalString'] do
    for var LNode: TTSNode in AUnit.Nodes(LKind) do
    begin
      var LText: string:= AUnit.Text(LNode);
      for var LMatch: TMatch in GTwice.Matches(LText) do
      begin
        var LFirst: string:= LMatch.Groups[1].Value;
        if (LMatch.Groups[2].Value <> LFirst.ToLower) or not MatchStr(LFirst, [LFirst.ToLower, 'The']) then Continue;
        var LFinding: TLintFinding:= AUnit.Finding(RULE_REPEATED_WORD, LNode, Format(MSG_TWICE, [LMatch.Groups[1].Value.ToLower]));
        LFinding.StartLine:= LFinding.StartLine + Copy(LText, 1, LMatch.Index - 1).CountChar(#10);
        if LMatch.Value.Contains(#10) and LineBefore(LText, LMatch.Index).Contains('//') then Continue;
        Result:= Result + [LFinding];
      end;
    end;
end;

initialization
  GTwice:= TRegEx.Create(WORD_TWICE, [roIgnoreCase, roCompiled]);

end.
