unit DRagLint.V210.NestedComment;

// Comments of one kind do not nest. When a block comment is not closed and a second one of the same kind follows, the
// first swallows every line up to the end of the second, and the compiler says nothing.

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: a block comment that holds the opening marker of its own kind.</summary>
  RULE_NESTED_COMMENT = 'nested-comment-marker';

/// <summary>Finds a block comment that was not closed and swallowed code up to the next comment of its kind.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per comment, on the comment. Reported only when the first line proves that the comment was meant to
/// end there (it follows code, or it ends in the closing marker of the other kind) and code was swallowed. A block that
/// was commented out on purpose and a comment style that repeats the opening marker are silent.</returns>
function CheckNestedComment(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  ;

const
  OPEN_BRACE = '{';
  OPEN_PAREN = '(*';
  CLOSE_BRACE = '}';
  CLOSE_PAREN = '*)';
  MSG_NESTED = 'This comment was not closed on its line, so the code up to the end of the next %s comment (line %d) is commented out';

{ True for text that holds a statement: an assignment, or an end of statement. }
function IsCode(const AText: string): Boolean;
begin
  Result:= AText.Contains(':=') or EndsStr(';', AText.Trim);
end;

{ Line index in ALines of the next opening marker when the comment swallowed code before it; 0 otherwise. }
function SwallowedUpTo(const ALines: TArray<string>; const AOpen: string): Integer;
begin
  var LCode: Boolean:= False;
  for var I: Integer:= 1 to High(ALines) do
  begin
    var P: Integer:= Pos(AOpen, ALines[I]);
    var LText: string:= if P > 0 then Copy(ALines[I], 1, P - 1) else ALines[I];
    if IsCode(LText) then LCode:= True;
    if P > 0 then Exit(if LCode then I else 0);
  end;
  Result:= 0;
end;

function CheckNestedComment(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  for var LNode: TTSNode in AUnit.Nodes('comment') do
  begin
    var LText: string:= AUnit.Text(LNode);
    var LBrace: Boolean:= StartsStr(OPEN_BRACE, LText);
    if not (LBrace or StartsStr(OPEN_PAREN, LText)) then Continue;
    var LOpen: string:= if LBrace then OPEN_BRACE else OPEN_PAREN;
    if PosEx(LOpen, LText, Length(LOpen) + 1) = 0 then Continue;
    var LLines: TArray<string>:= LText.Split([#10]);
    var LFirst: string:= Copy(LLines[0], Length(LOpen) + 1).Trim;
    if (LFirst = '') or IsCode(LFirst) then Continue;
    if (AUnit.TextBefore(LNode).Trim = '') and not EndsStr(if LBrace then CLOSE_PAREN else CLOSE_BRACE, LFirst) then Continue;
    var LLine: Integer:= SwallowedUpTo(LLines, LOpen);
    if LLine > 0 then
      Result:= Result + [AUnit.Finding(RULE_NESTED_COMMENT, LNode, Format(MSG_NESTED, [LOpen, TBugShapeUnit.LineOf(LNode) + LLine]))];
  end;
end;

end.