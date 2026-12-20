unit DRagLint.V210.PCharCompare;

{ Rule pchar-address-compare. `PChar(A) = PChar(B)` compares two addresses: it is False for equal texts held in two
  strings. `PChar(A) = 'text'` and `PChar(A) = B` compare the text (the compiler converts the pointer), so they are silent. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: two strings cast to PChar and compared with = or &lt;&gt;.</summary>
  RULE_PCHAR_ADDRESS_COMPARE = 'pchar-address-compare';

/// <summary>Finds comparisons of two strings through their PChar casts.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per comparison. Silent unless both cast operands are proven strings: comparing
/// two real pointers into one buffer is legitimate.</returns>
function CheckPCharCompare(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  ;

const
  CASTS: array[0..2] of string = ('pchar', 'pwidechar', 'pansichar');
  MSG = '%s compares two addresses, not the texts: it is False for equal strings held in two variables. Compare the strings ' +
    '(%s = %s) or call StrComp';

function CastArg(AUnit: TBugShapeUnit; const ANode: TTSNode; out AArg: TTSNode): Boolean;
begin
  AArg:= Default(TTSNode);
  var LCall: TTSNode:= TBugShapeUnit.Strip(ANode);
  Result:= (not LCall.IsNull) and (LCall.NodeType = 'exprCall') and MatchStr(AUnit.Key(LCall.ChildByField('entity')), CASTS)
    and (TBugShapeUnit.ArgCount(LCall) = 1);
  if Result then AArg:= TBugShapeUnit.Arg(LCall, 0);
end;

function CheckPCharCompare(AUnit: TBugShapeUnit): TArray<TLintFinding>;
var
  LLeft : TTSNode;
  LRight: TTSNode;
begin
  Result:= nil;
  for var LNode: TTSNode in AUnit.Nodes('exprBinary') do
  begin
    if not MatchStr(TBugShapeUnit.Op(LNode), ['kEq', 'kNeq']) then Continue;
    if not (CastArg(AUnit, LNode.ChildByField('lhs'), LLeft) and CastArg(AUnit, LNode.ChildByField('rhs'), LRight)) then Continue;
    if (AUnit.Key(LLeft) <> AUnit.Key(LRight)) and AUnit.IsString(LLeft) and AUnit.IsString(LRight) then
      Result:= Result + [AUnit.Finding(RULE_PCHAR_ADDRESS_COMPARE, LNode,
        Format(MSG, [AUnit.Text(LNode), AUnit.Text(LLeft), AUnit.Text(LRight)]))];
  end;
end;

end.
