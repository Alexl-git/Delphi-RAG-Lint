unit DRagLint.V210.OnlyReraises;

{ try .. except raise; end: the handler gives the exception back unchanged, so the whole try does nothing. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: an except part that does nothing but raise the exception again.</summary>
  RULE_EXCEPT_ONLY_RERAISES = 'except-only-reraises';

/// <summary>Finds a try..except whose every handler is a bare `raise`.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per try, on its `except`. Silent when one handler does anything else (a bare raise that lets one
/// class pass is then needed) and when the try holds a compiler directive.</returns>
function CheckOnlyReraises(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  ;

const
  MSG_RERAISE = 'Every handler here only raises the exception again: the try..except has no effect. Remove it, or handle the exception';

{ True when ANode, a statement or a handler, holds one bare raise and nothing else. ACount counts the raises found. }
function IsBareRaise(const ANode: TTSNode; var ACount: Integer): Boolean;
begin
  if ANode.NodeType = 'raise' then
  begin
    Inc(ACount);
    Exit(ANode.NamedChildCount = 1);
  end;
  if not MatchStr(ANode.NodeType, ['statements', 'block', 'exceptionHandler', 'exceptionElse']) then
    Exit(MatchStr(ANode.NodeType, ['comment', 'kOn', 'identifier', 'typeref', 'kDo', 'kElse', 'kBegin', 'kEnd']));
  var LBefore: Integer:= ACount;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    if not IsBareRaise(ANode.NamedChild(I), ACount) then Exit(False);
  Result:= ACount > LBefore;  // an empty handler swallows the exception
end;

function CheckOnlyReraises(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  for var LTry: TTSNode in AUnit.Nodes('try') do
  begin
    var LExcept: TTSNode:= TBugShapeUnit.ChildOfType(LTry, 'kExcept');
    if LExcept.IsNull then Continue;
    var LRaises: Integer:= 0;
    var LBare: Boolean:= True;
    for var I: Integer:= 0 to LTry.NamedChildCount - 1 do
    begin
      var LPart: TTSNode:= LTry.NamedChild(I);
      if LPart.StartByte <= LExcept.StartByte then Continue;
      LBare:= LBare and IsBareRaise(LPart, LRaises);
    end;
    if LBare and (LRaises > 0) and not AUnit.HasDirective(LTry) then
      Result:= Result + [AUnit.Finding(RULE_EXCEPT_ONLY_RERAISES, LExcept, MSG_RERAISE)];
  end;
end;

end.
