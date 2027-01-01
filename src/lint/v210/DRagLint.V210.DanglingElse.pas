unit DRagLint.V210.DanglingElse;

{ An else belongs to the nearest if. Indented like an outer if, it reads as the else of that one. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: an else that is indented like an outer if.</summary>
  RULE_DANGLING_ELSE = 'dangling-else';

/// <summary>Finds an `else` that starts a line under an outer `if` while the compiler gives it to an inner one.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per else, on the `else`. Silent when both ifs start on one line, when the else is indented like
/// neither of them, and when a compiler directive stands inside the outer if.</returns>
function CheckDanglingElse(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  DRagLint.Analysis.Cfg,
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  ;

const
  N_IF = 'if';
  MSG_DANGLING = 'This else is indented like the if on line %d, but it belongs to the if on line %d. ' +
    'Put begin..end around the inner if, or indent the else with it';

{ The enclosing `if` without an else that stands at the indent AIndent; a null node when there is none. }
function OuterIfAt(AUnit: TBugShapeUnit; const AInner: TTSNode; const AIndent: string): TTSNode;
begin
  Result:= AInner.Parent;
  while (not Result.IsNull) and MatchStr(Result.NodeType, [N_IF, 'for', 'foreach', 'while', 'with']) do
  begin
    if (Result.NodeType = N_IF) and (AUnit.Indent(Result) = AIndent) then Exit;
    Result:= Result.Parent;
  end;
  Result:= Default(TTSNode);
end;

function CheckDanglingElse(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  for var LInner: TTSNode in AUnit.Nodes('ifElse') do
  begin
    var LElse: TTSNode:= ShapeChild(LInner, 'kElse');
    if LElse.IsNull or IsElseOfCase(LInner) or (AUnit.TextBefore(LElse).Trim <> '') then Continue;
    var LIndent: string:= AUnit.TextBefore(LElse);
    var LInnerIndent: string:= AUnit.Indent(LInner);
    if not (StartsStr(LIndent, LInnerIndent) and (Length(LInnerIndent) > Length(LIndent))) then Continue;
    var LOuter: TTSNode:= OuterIfAt(AUnit, LInner, LIndent);
    if LOuter.IsNull or AUnit.HasDirective(LOuter) then Continue;
    Result:= Result + [AUnit.Finding(RULE_DANGLING_ELSE, LElse,
      Format(MSG_DANGLING, [TBugShapeUnit.LineOf(LOuter), TBugShapeUnit.LineOf(LInner)]))];
  end;
end;

end.
