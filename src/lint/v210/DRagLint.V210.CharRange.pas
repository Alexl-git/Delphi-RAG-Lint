unit DRagLint.V210.CharRange;

{ Rule char-range-almost-complete. `['a'..'y']`, `['A'..'Y']`, `['0'..'8']`: the last character of the class is missing. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: a character range that stops one short of the whole class.</summary>
  RULE_CHAR_RANGE_ALMOST = 'char-range-almost-complete';

/// <summary>Finds character ranges in sets and case labels that miss the last letter or digit.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per range. Silent when the missing character is written on its own in the same routine (outside
/// a routine: in the same set): the code then handles it separately, as a carry or a special case.</returns>
function CheckCharRange(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  ;

const
  ALMOST: array[0..2] of string = ('''a''..''y''', '''A''..''Y''', '''0''..''8''');
  MISSING: array[0..2] of string = ('''z''', '''Z''', '''9''');
  MSG = 'The range %s leaves out %s: it covers the whole class but its last character. Write the full range, or handle %1:s ' +
    'explicitly';

function MentionsAlone(AUnit: TBugShapeUnit; const ARange: TTSNode; const ALiteral: string): Boolean;
begin
  var LScope: TTSNode:= TBugShapeUnit.Routine(ARange);
  if LScope.IsNull then LScope:= ARange.Parent;
  for var LText: TTSNode in AUnit.Nodes('literalString') do
    if (AUnit.Text(LText) = ALiteral) and (LText.Parent.NodeType <> 'range')
        and (LText.StartByte >= LScope.StartByte) and (LText.EndByte <= LScope.EndByte) then Exit(True);
  Result:= False;
end;

function CheckCharRange(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  for var LNode: TTSNode in AUnit.Nodes('range') do
  begin
    if not MatchStr(LNode.Parent.NodeType, ['exprBrackets', 'caseLabel']) then Continue;
    var LIndex: Integer:= IndexStr(AUnit.Text(LNode).Replace(' ', ''), ALMOST);
    if (LIndex >= 0) and not MentionsAlone(AUnit, LNode, MISSING[LIndex]) then
      Result:= Result + [AUnit.Finding(RULE_CHAR_RANGE_ALMOST, LNode, Format(MSG, [AUnit.Text(LNode), MISSING[LIndex]]))];
  end;
end;

end.
