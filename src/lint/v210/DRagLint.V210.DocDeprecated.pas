unit DRagLint.V210.DocDeprecated;

// A comment says "deprecated", the declaration does not: the compiler warns nobody.

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: a declaration whose comment calls it deprecated and that lacks the directive.</summary>
  RULE_DOC_DEPRECATED = 'doc-deprecated-without-directive';

/// <summary>Finds a routine or a type that only its comment calls deprecated.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per declaration. A comment counts when it stands directly above the declaration and one of its lines
/// opens with the word or with a `deprecated` tag. Silent for an implementation, for a declaration with the
/// directive, and for a comment that mentions the word inside a sentence.</returns>
function CheckDocDeprecated(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , TreeSitter
  ;

const
  N_COMMENT = 'comment';
  DEPRECATED_WORD = 'deprecated';
  LINE_LEAD = '[\s/{(*!]*(?:<summary>\s*)?';
  { The word opens the comment, or opens a line with a capital (a wrapped sentence goes on in lower case); or it is a tag. }
  DEPRECATED_LINE = '(?:\A' + LINE_LEAD + '(?i:deprecated)|(?m:^)' + LINE_LEAD + 'D(?:eprecated|EPRECATED))' +
    '\**\s*(?:[.:,;!\-})*<]|(?m:$)|(?i:use|since|in favou?r|as of|because)\b)|(?m:^)' + LINE_LEAD + '(?i:<deprecated\b|[@\\]deprecated\b)';
  MSG_DEPRECATED = 'The comment calls %s deprecated, but the declaration has no deprecated directive: the compiler warns no caller. ' +
    'Add deprecated ''<what to use instead>''';

var
  GDeprecated: TRegEx;

{ The comment block directly above a declaration, '' when there is none. }
function CommentAbove(AUnit: TBugShapeUnit; const ADecl: TTSNode): string;
begin
  Result:= '';
  var LLine: Integer:= TBugShapeUnit.LineOf(ADecl);
  var LNode: TTSNode:= ADecl.PrevNamedSibling;
  while (not LNode.IsNull) and (LNode.NodeType = N_COMMENT) and (Integer(LNode.EndPoint.row) + 1 >= LLine - 1)
    and (AUnit.TextBefore(LNode).Trim = '') do
  begin
    Result:= AUnit.Text(LNode) + #10 + Result;
    LLine:= TBugShapeUnit.LineOf(LNode);
    LNode:= LNode.PrevNamedSibling;
  end;
end;

{ True when the declaration itself, not one of its members, carries the directive. }
function HasDirective(const ANode: TTSNode): Boolean;
begin
  Result:= False;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
  begin
    var LChild: TTSNode:= ANode.NamedChild(I);
    if (LChild.NodeType = 'kDeprecated') or (MatchStr(LChild.NodeType, ['type', 'declClass', 'declIntf', 'procAttribute']) and HasDirective(LChild)) then
      Exit(True);
  end;
end;

function CheckDocDeprecated(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  for var LKind: string in ['declProc', 'declType'] do
    for var LDecl: TTSNode in AUnit.Nodes(LKind) do
    begin
      if (not TBugShapeUnit.Routine(LDecl).IsNull) or not GDeprecated.IsMatch(CommentAbove(AUnit, LDecl)) then Continue;
      var LName: TTSNode:= ShapeChild(LDecl, 'identifier');
      if LName.IsNull or HasDirective(LDecl) then Continue;
      if not (AUnit.TextAfter(LName) + AUnit.TextAfter(LDecl)).ToLower.Contains(DEPRECATED_WORD) then
        Result:= Result + [AUnit.Finding(RULE_DOC_DEPRECATED, LName, Format(MSG_DEPRECATED, [AUnit.Text(LName)]))];
    end;
end;

initialization
  GDeprecated:= TRegEx.Create(DEPRECATED_LINE, [roCompiled]);

end.
