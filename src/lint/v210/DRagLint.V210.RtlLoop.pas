unit DRagLint.V210.RtlLoop;

{ Rule hand-written-rtl-loop. A counting loop whose whole body copies, clears, searches or repeats one element at a time,
  where the RTL has one call for it. }

interface

uses
  DRagLint.V210.BugShape.Support
  , DRagLint.V210.Modern.Support // dl:unit DRagLint.V210.Modern.Support accepted -- the shared category / severity consts of this rule family are declared once there
  ;

const
  /// <summary>Rule id: a loop that an RTL routine replaces.</summary>
  RULE_HAND_WRITTEN_RTL_LOOP = 'hand-written-rtl-loop';

/// <summary>Finds `for .. to` loops that do the work of StringOfChar, FillChar, Move / Copy, or IndexOf / Contains.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One hit per loop. Silent when the declared types of the arrays, lists and strings are unknown, and for a
/// search over a part of the elements. Fixable only for
/// StringOfChar with a one-character literal, a `string` local and a bound that is an Integer local or a number.</returns>
function CheckRtlLoop(AUnit: TBugShapeUnit): TArray<TModernHit>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  , DRagLint.V151.CMP.Support
  ;

const
  N_ASSIGN = 'assignment';
  N_BINARY = 'exprBinary';
  F_LEFT = 'lhs';
  F_RIGHT = 'rhs';
  TYPE_STRING = 'string';
  IDX_HEAD = 1;          { for, I:= A, to, B, do, body }
  IDX_DIRECTION = 2;
  IDX_LIMIT = 3;
  IDX_THEN = 3;          { if, condition, then, branch }
  GENERIC_ARRAY = 'tarray<';
  OF_WORD = ' of ';
  PLAIN_ELEMENTS: array[0..18] of string = ('byte', 'word', 'integer', 'cardinal', 'int64', 'uint64', 'shortint', 'smallint',
    'longint', 'longword', 'char', 'ansichar', 'widechar', 'boolean', 'single', 'double', 'extended', 'currency', 'nativeint');
  ZERO_VALUES: array[0..5] of string = ('0', '0.0', 'false', '#0', '$0', '$00');
  MSG_REPEAT = 'Loop appends one character at a time: StringOfChar(%s, count) builds the text in one allocation';
  MSG_FILL = 'Loop clears %s one element at a time: FillChar (or a fresh SetLength) does it in one call';
  MSG_COPY = 'Loop copies %s to %s one element at a time: Move, or Copy for a whole dynamic array, does it in one call';
  MSG_SEARCH = 'Loop searches %s one element at a time: %s does it in one call';

type
  { A `for I:= First to Last do Only` loop. }
  TCountLoop = record
    Node   : TTSNode;
    Counter: string;     { lower case }
    First  : TTSNode;
    Last   : TTSNode;
    Only   : TTSNode;    { the one statement of the body }
  end;

function ReadLoop(AUnit: TBugShapeUnit; const ANode: TTSNode; out ALoop: TCountLoop): Boolean;
begin
  ALoop:= Default(TCountLoop);
  var LParts: TArray<TTSNode>:= TModern.Parts(ANode);
  if (Length(LParts) <= IDX_LIMIT) or (LParts[IDX_HEAD].NodeType <> N_ASSIGN) or (LParts[IDX_DIRECTION].NodeType <> 'kTo') then Exit(False);
  var LVar: TTSNode:= TModern.Assigned(LParts[IDX_HEAD]);
  var LBody: TArray<TTSNode>:= TModern.Statements(LParts[High(LParts)]);
  if (not TModern.IsName(LVar)) or (Length(LBody) <> 1) or TModern.InWith(ANode) then Exit(False);
  ALoop.Node:= ANode;
  ALoop.Counter:= AUnit.Key(LVar);
  ALoop.First:= LParts[IDX_HEAD].ChildByField(F_RIGHT);
  ALoop.Last:= TBugShapeUnit.Strip(LParts[IDX_LIMIT]);
  ALoop.Only:= LBody[0];
  Result:= True;
end;

{ Name of the array or list that `X[I]` reads with the bare counter; a null node for anything else. }
function IndexedBy(AUnit: TBugShapeUnit; const ANode: TTSNode; const ACounter: string): TTSNode;
begin
  Result:= Default(TTSNode);
  var LNode: TTSNode:= TBugShapeUnit.Strip(ANode);
  if LNode.IsNull or (LNode.NodeType <> 'exprSubscript') or (LNode.NamedChildCount <> 2) then Exit;
  if TModern.IsName(LNode.NamedChild(0)) and (AUnit.Key(LNode.NamedChild(1)) = ACounter) then Result:= LNode.NamedChild(0);
end;

{ Element type of a declared array: `array of Byte`, `array[0..9] of Byte`, `TArray<Byte>`, TBytes; '' for anything else. }
function ElementType(AUnit: TBugShapeUnit; const AName: TTSNode): string;
begin
  var LType: string:= AUnit.DeclText(AName).ToLower;
  Result:= '';
  if LType = 'tbytes' then Exit('byte');
  if StartsStr(GENERIC_ARRAY, LType) then Exit(Copy(LType, Length(GENERIC_ARRAY) + 1, Length(LType) - Length(GENERIC_ARRAY) - 1));
  if not StartsStr('array', LType) then Exit;
  var LOf: Integer:= Pos(OF_WORD, LType);
  if LOf > 0 then Result:= Copy(LType, LOf + Length(OF_WORD), MaxInt).Trim;
end;

{ `S:= S + ' '` or `S:= ' ' + S`: the character operand, and whether it comes after S. }
function RepeatedChar(AUnit: TBugShapeUnit; const AAssign: TTSNode; out AChar: TTSNode; out AAfter: Boolean): Boolean;
begin
  AChar:= Default(TTSNode);
  AAfter:= False;
  var LSum: TTSNode:= AAssign.ChildByField(F_RIGHT);
  var LTarget: TTSNode:= AAssign.ChildByField(F_LEFT);
  if LSum.IsNull or (LSum.NodeType <> N_BINARY) or (TBugShapeUnit.Op(LSum) <> 'kAdd') or not TModern.IsName(LTarget)
      or not AUnit.IsString(LTarget) then Exit(False);
  AAfter:= AUnit.Key(LSum.ChildByField(F_LEFT)) = AUnit.Key(LTarget);
  if not AAfter and (AUnit.Key(LSum.ChildByField(F_RIGHT)) <> AUnit.Key(LTarget)) then Exit(False);
  AChar:= LSum.ChildByField(if AAfter then F_RIGHT else F_LEFT);
  Result:= Length(TModern.StringValue(AUnit, AChar)) = 1;
end;

{ Number of passes of `1 to N` or `0 to N - 1` as text, N an Integer local or a number; '' for any other loop. }
function PassCount(AUnit: TBugShapeUnit; const ALoop: TCountLoop): string;
begin
  Result:= '';
  var LCount: TTSNode:= ALoop.Last;
  if AUnit.Key(ALoop.First) = '0' then
  begin
    if (LCount.NodeType <> N_BINARY) or (TBugShapeUnit.Op(LCount) <> 'kSub') or (AUnit.Key(LCount.ChildByField(F_RIGHT)) <> '1') then Exit;
    LCount:= LCount.ChildByField(F_LEFT);
  end
  else if AUnit.Key(ALoop.First) <> '1' then Exit;
  if (LCount.NodeType = 'literalNumber') or (TModern.IsName(LCount) and SameText(AUnit.LocalType(LCount), 'Integer')) then
    Result:= AUnit.Text(LCount);
end;

function RepeatHit(AUnit: TBugShapeUnit; const ALoop: TCountLoop; out AHit: TModernHit): Boolean;
var
  LChar : TTSNode;
  LAfter: Boolean;
begin
  AHit:= Default(TModernHit);
  if not RepeatedChar(AUnit, ALoop.Only, LChar, LAfter) then Exit(False);
  Result:= True;
  AHit:= TModern.Hit(AUnit, RULE_HAND_WRITTEN_RTL_LOOP, MODERN_SEVERITY, ALoop.Node, Format(MSG_REPEAT, [AUnit.Text(LChar)]));
  var LCount: string:= PassCount(AUnit, ALoop);
  var LTarget: TTSNode:= ALoop.Only.ChildByField(F_LEFT);
  if (LCount = '') or (LChar.NodeType <> 'literalString') or not SameText(AUnit.LocalType(LTarget), TYPE_STRING) then Exit;
  var LCall: string:= Format('StringOfChar(%s, %s)', [AUnit.Text(LChar), LCount]);
  var LName: string:= AUnit.Text(LTarget);
  var LNew: string:= LName + ':= ' + (if LAfter then LName + ' + ' + LCall else LCall + ' + ' + LName);
  if AUnit.Text(ALoop.Node).EndsWith(';') then LNew:= LNew + ';';
  TModern.Replace(AHit, ALoop.Node, LNew);
end;

{ `A[I]:= 0` over an array of plain values, or `B[I]:= A[I]` between two arrays with the same plain element type. }
function ArrayHit(AUnit: TBugShapeUnit; const ALoop: TCountLoop; out AHit: TModernHit): Boolean;
begin
  AHit:= Default(TModernHit);
  var LTarget: TTSNode:= IndexedBy(AUnit, ALoop.Only.ChildByField(F_LEFT), ALoop.Counter);
  if LTarget.IsNull then Exit(False);
  var LElement: string:= ElementType(AUnit, LTarget);
  if not MatchStr(LElement, PLAIN_ELEMENTS) then Exit(False);
  var LValue: TTSNode:= TBugShapeUnit.Strip(ALoop.Only.ChildByField(F_RIGHT));
  var LMessage: string:= Format(MSG_FILL, [AUnit.Text(LTarget)]);
  if not MatchStr(AUnit.Key(LValue), ZERO_VALUES) then
  begin
    var LSource: TTSNode:= IndexedBy(AUnit, LValue, ALoop.Counter);
    if LSource.IsNull or (AUnit.Key(LSource) = AUnit.Key(LTarget)) or (ElementType(AUnit, LSource) <> LElement) then Exit(False);
    LMessage:= Format(MSG_COPY, [AUnit.Text(LSource), AUnit.Text(LTarget)]);
  end;
  AHit:= TModern.Hit(AUnit, RULE_HAND_WRITTEN_RTL_LOOP, MODERN_SEVERITY, ALoop.Node, LMessage);
  Result:= True;
end;

{ `I` or True: the answer of a search. }
function IsAnswer(AUnit: TBugShapeUnit; const AValue: TTSNode; const ACounter: string): Boolean;
begin
  Result:= (not AValue.IsNull) and ((AUnit.Key(AValue) = ACounter) or (AValue.NodeType = 'kTrue'));
end;

{ True when the branch only notes the answer (`Result:= I`, `Found:= True`) and leaves the loop. }
function NotesAndLeaves(AUnit: TBugShapeUnit; const ABranch: TTSNode; const ACounter: string): Boolean;
begin
  Result:= False;
  var LStatements: TArray<TTSNode>:= TModern.Statements(ABranch);
  if Length(LStatements) = 1 then
  begin
    var LCall: TTSNode:= TModern.CallOf(LStatements[0]);
    Result:= (not LCall.IsNull) and (TModern.CalledName(AUnit, LCall) = 'exit') and IsAnswer(AUnit, TBugShapeUnit.Arg(LCall, 0), ACounter);
  end
  else if Length(LStatements) = 2 then
    Result:= (LStatements[0].NodeType = N_ASSIGN) and IsAnswer(AUnit, LStatements[0].ChildByField(F_RIGHT), ACounter)
      and MatchStr(AUnit.Key(LStatements[1]).TrimRight([';']), ['exit', 'break']);
end;

{ The call that searches the list or array AList; '' when its type is unknown or its elements are no plain values. }
function SearchCall(AUnit: TBugShapeUnit; const AList: TTSNode): string;
begin
  Result:= '';
  if SameText(CmpLeaf(AUnit.DeclText(AList)), 'TList') then Exit(AUnit.Text(AList) + '.IndexOf / Contains');
  var LElement: string:= ElementType(AUnit, AList);
  if MatchStr(LElement, PLAIN_ELEMENTS) or (LElement = TYPE_STRING) then Result:= 'TArray.IndexOf<T> / TArray.Contains<T>';
end;

{ True when the loop visits every element: `0 to High(A)`, `0 to A.Count - 1`, `0 to Length(A) - 1`, or Low(A) as the start.
  IndexOf over an array of which a part is in use would also look at the rest. }
function VisitsAll(AUnit: TBugShapeUnit; const ALoop: TCountLoop; const AList: TTSNode): Boolean;
begin
  var LName: string:= AUnit.Key(AList);
  Result:= MatchStr(AUnit.Key(ALoop.First), ['0', 'low(' + LName + ')'])
    and MatchStr(AUnit.Key(ALoop.Last), ['high(' + LName + ')', 'length(' + LName + ')-1', LName + '.count-1']);
end;

{ `if A[I] = X then Exit(I)`. }
function SearchHit(AUnit: TBugShapeUnit; const ALoop: TCountLoop; out AHit: TModernHit): Boolean;
begin
  AHit:= Default(TModernHit);
  var LParts: TArray<TTSNode>:= TModern.Parts(ALoop.Only);
  if (ALoop.Only.NodeType <> 'if') or (Length(LParts) <= IDX_THEN) then Exit(False);
  var LCond: TTSNode:= TBugShapeUnit.Strip(LParts[1]);
  if (LCond.NodeType <> N_BINARY) or (TBugShapeUnit.Op(LCond) <> 'kEq') then Exit(False);
  var LWanted: TTSNode:= LCond.ChildByField(F_RIGHT);
  var LList: TTSNode:= IndexedBy(AUnit, LCond.ChildByField(F_LEFT), ALoop.Counter);
  if LList.IsNull then
  begin
    LList:= IndexedBy(AUnit, LWanted, ALoop.Counter);
    LWanted:= LCond.ChildByField(F_LEFT);
  end;
  if LList.IsNull or (TModern.CountName(AUnit, LWanted, ALoop.Counter) > 0) or not NotesAndLeaves(AUnit, LParts[IDX_THEN], ALoop.Counter) then Exit(False);
  if not VisitsAll(AUnit, ALoop, LList) then Exit(False);
  var LCall: string:= SearchCall(AUnit, LList);
  Result:= LCall <> '';
  if Result then AHit:= TModern.Hit(AUnit, RULE_HAND_WRITTEN_RTL_LOOP, MODERN_SEVERITY, ALoop.Node, Format(MSG_SEARCH, [AUnit.Text(LList), LCall]));
end;

function CheckRtlLoop(AUnit: TBugShapeUnit): TArray<TModernHit>;
var
  LLoop: TCountLoop;
  LHit : TModernHit;
begin
  Result:= nil;
  for var LNode: TTSNode in AUnit.Nodes('for') do
  begin
    if not ReadLoop(AUnit, LNode, LLoop) then Continue;
    if (if LLoop.Only.NodeType = N_ASSIGN then RepeatHit(AUnit, LLoop, LHit) or ArrayHit(AUnit, LLoop, LHit)
        else SearchHit(AUnit, LLoop, LHit)) then Result:= Result + [LHit];
  end;
end;

end.
