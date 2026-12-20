unit DRagLint.V210.ReplaceNoEffect;

{ A text replacement that cannot change its input: the search text is empty, or both texts are the same. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: a replacement with an empty pattern, or with the pattern as its own replacement.</summary>
  RULE_REPLACE_NO_EFFECT = 'replace-without-effect';

/// <summary>Finds StringReplace, ReplaceStr, ReplaceText and string.Replace calls that return their input unchanged.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per call. Silent for a case-insensitive replacement by the same text (it normalises the case),
/// for flags the code cannot read, and for a method call on anything but a proven string.</returns>
function CheckReplaceNoEffect(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  , DRagLint.V151.CMP.Support
  ;

const
  MSG_EMPTY = '%s searches for an empty text: nothing is ever replaced';
  MSG_SAME = '%s replaces %s by itself: the result is always the input';
  EMPTY_LITERAL = '''''';
  FLAGS_AFTER_PATTERN = 2;

type
  TReplaceCall = record
    Pattern      : TTSNode;
    NewText      : TTSNode;
    CaseSensitive: Boolean;   // proven, not assumed
  end;

function ReadCall(AUnit: TBugShapeUnit; const ACall: TTSNode; out AItem: TReplaceCall): Boolean;
begin
  AItem:= Default(TReplaceCall);
  var LEntity: TTSNode:= ACall.ChildByField('entity');
  var LName: string:= CmpLeaf(AUnit.Key(LEntity));
  var LFirst: Integer:= 1;
  if LName = 'replace' then
  begin
    if (LEntity.NodeType <> 'exprDot') or not AUnit.IsString(LEntity.ChildByField('lhs')) then Exit(False);
    LFirst:= 0;
  end
  else if not MatchStr(LName, ['stringreplace', 'replacestr', 'ansireplacestr', 'replacetext', 'ansireplacetext']) then Exit(False);
  AItem.Pattern:= TBugShapeUnit.Strip(TBugShapeUnit.Arg(ACall, LFirst));
  AItem.NewText:= TBugShapeUnit.Strip(TBugShapeUnit.Arg(ACall, LFirst + 1));
  Result:= not (AItem.Pattern.IsNull or AItem.NewText.IsNull);
  var LFlags: string:= AUnit.Key(TBugShapeUnit.Arg(ACall, LFirst + FLAGS_AFTER_PATTERN));
  AItem.CaseSensitive:= (not EndsStr('text', LName)) and ((LFlags = '') or (StartsStr('[', LFlags) and not LFlags.Contains('rfignorecase')));
end;

{ The same literal, or the same local or constant, twice. }
function IsSameText(AUnit: TBugShapeUnit; const ALeft, ARight: TTSNode): Boolean;
begin
  if ALeft.NodeType <> ARight.NodeType then Exit(False);
  if ALeft.NodeType = 'literalString' then Exit(AUnit.Text(ALeft) = AUnit.Text(ARight));
  Result:= (ALeft.NodeType = 'identifier') and (AUnit.Key(ALeft) = AUnit.Key(ARight))
    and (AUnit.IsLocalName(ALeft) or AUnit.IsConstantName(ALeft));
end;

function CheckReplaceNoEffect(AUnit: TBugShapeUnit): TArray<TLintFinding>;
var
  LItem: TReplaceCall;
begin
  Result:= nil;
  for var LCall: TTSNode in AUnit.Nodes('exprCall') do
  begin
    if not ReadCall(AUnit, LCall, LItem) then Continue;
    var LName: string:= AUnit.Text(LCall.ChildByField('entity'));
    if AUnit.Text(LItem.Pattern) = EMPTY_LITERAL then
      Result:= Result + [AUnit.Finding(RULE_REPLACE_NO_EFFECT, LCall, Format(MSG_EMPTY, [LName]))]
    else if LItem.CaseSensitive and IsSameText(AUnit, LItem.Pattern, LItem.NewText) then
      Result:= Result + [AUnit.Finding(RULE_REPLACE_NO_EFFECT, LCall, Format(MSG_SAME, [LName, AUnit.Text(LItem.Pattern)]))];
  end;
end;

end.
