unit DRagLint.V210.LoopCounter;

{ Rule hand-kept-loop-counter. A second variable that starts at a known value before a counting loop and goes up by one on
  every pass always stands at a fixed distance from the loop variable. }

interface

uses
  DRagLint.V210.BugShape.Support
  , DRagLint.V210.Modern.Support // dl:unit DRagLint.V210.Modern.Support accepted -- the shared category / severity consts of this rule family are declared once there
  ;

const
  /// <summary>Rule id: a counter kept by hand beside the loop variable.</summary>
  RULE_HAND_KEPT_COUNTER = 'hand-kept-loop-counter';

/// <summary>Finds counters that repeat the variable of a `for .. to` loop.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One hit per increment. Silent for a counter that is no whole-number local (a pointer walking along), when the increment is conditional, when the loop has a Continue, when the counter is
/// written anywhere else in the loop or passed on as a bare argument, when no plain assignment before the loop sets it, and
/// when the counter is read after the loop.</returns>
function CheckLoopCounter(AUnit: TBugShapeUnit): TArray<TModernHit>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Math
  , TreeSitter
  ;

const
  N_ASSIGN = 'assignment';
  F_LEFT = 'lhs';
  F_RIGHT = 'rhs';
  IDX_HEAD = 1;        { for, I:= A, to, B, do, body }
  IDX_DIRECTION = 2;
  COUNTER_TYPES: array[0..8] of string = ('integer', 'int64', 'cardinal', 'word', 'byte', 'smallint', 'shortint', 'longint', 'nativeint');
  MSG = '%s goes up by one on every pass, like %s: up to this line it is %s. One of the two variables is enough';

{ The variable AStatement raises by exactly one (`Inc(K)`, `Inc(K, 1)`, `K:= K + 1`); a null node for anything else. }
function RaisedByOne(AUnit: TBugShapeUnit; const AStatement: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  var LCall: TTSNode:= TModern.CallOf(AStatement);
  if not LCall.IsNull then
  begin
    if AUnit.Key(LCall.ChildByField('entity')) <> 'inc' then Exit;
    if (TBugShapeUnit.ArgCount(LCall) = 1) or (AUnit.Key(TBugShapeUnit.Arg(LCall, 1)) = '1') then Result:= TBugShapeUnit.Arg(LCall, 0);
  end
  else if AStatement.NodeType = N_ASSIGN then
  begin
    var LName: string:= AUnit.Key(AStatement.ChildByField(F_LEFT));
    var LValue: string:= AUnit.Key(AStatement.ChildByField(F_RIGHT));
    if (LValue = LName + '+1') or (LValue = '1+' + LName) then Result:= AStatement.ChildByField(F_LEFT);
  end;
  if not TModern.IsName(Result) then Result:= Default(TTSNode);
end;

{ True when ANode may change ALowName: an assignment to it, its address, or the bare name as a call argument. }
function MayChange(AUnit: TBugShapeUnit; const ANode: TTSNode; const ALowName: string): Boolean;
begin
  if ANode.IsNull then Exit(False);
  var LKind: string:= ANode.NodeType;
  if (LKind = N_ASSIGN) and (AUnit.Key(ANode.ChildByField(F_LEFT)) = ALowName) then Exit(True);
  if (LKind = 'exprUnary') and (AUnit.Key(ANode) = '@' + ALowName) then Exit(True);
  if (LKind = 'exprArgs') and (ANode.Parent.NodeType = 'exprCall') then
    for var LArg: TTSNode in TModern.Parts(ANode) do
      if AUnit.Key(LArg) = ALowName then Exit(True);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    if MayChange(AUnit, ANode.NamedChild(I), ALowName) then Exit(True);
  Result:= False;
end;

{ The value the statement before ALoop gives to ALowName; a null node when the nearest statement that names it does
  anything else. }
function StartValue(AUnit: TBugShapeUnit; const ALoop: TTSNode; const ALowName: string): TTSNode;
begin
  Result:= Default(TTSNode);
  if ALoop.Parent.NodeType <> 'block' then Exit;
  var LBefore: TTSNode:= Default(TTSNode);
  for var LStatement: TTSNode in TModern.Statements(ALoop.Parent) do
  begin
    if LStatement.StartByte >= ALoop.StartByte then Break;
    if TModern.CountName(AUnit, LStatement, ALowName) > 0 then LBefore:= LStatement;
  end;
  if LBefore.IsNull or (LBefore.NodeType <> N_ASSIGN) then Exit;
  if AUnit.Key(TModern.Assigned(LBefore)) = ALowName then Result:= LBefore.ChildByField(F_RIGHT);
end;

{ The first part of AParent behind ANode that names ALowName; a null node when none does. }
function NextNaming(AUnit: TBugShapeUnit; const AParent, ANode: TTSNode; const ALowName: string): TTSNode;
begin
  for var LPart: TTSNode in TModern.Parts(AParent) do
    if (LPart.StartByte >= ANode.EndByte) and (TModern.CountName(AUnit, LPart, ALowName) > 0) then Exit(LPart);
  Result:= Default(TTSNode);
end;

{ True when the routine reads ALowName after ALoop: something names it before a plain assignment gives it a new value. }
function ReadAfter(AUnit: TBugShapeUnit; const ALoop: TTSNode; const ALowName: string): Boolean;
begin
  var LNode: TTSNode:= ALoop;
  while (not LNode.Parent.IsNull) and (LNode.NodeType <> 'defProc') do
  begin
    var LNext: TTSNode:= NextNaming(AUnit, LNode.Parent, LNode, ALowName);
    if not LNext.IsNull then
      Exit((LNext.NodeType <> N_ASSIGN) or (AUnit.Key(TModern.Assigned(LNext)) <> ALowName)
        or (TModern.CountName(AUnit, LNext.ChildByField(F_RIGHT), ALowName) > 0));
    LNode:= LNode.Parent;
  end;
  Result:= False;
end;
{ `equal to I`, `I + 2`, `I - 1` for known distances an Integer holds, `I + (start of K) - (start of I)` otherwise. }
function Distance(AUnit: TBugShapeUnit; const ALoopVar: string; const ACounterStart, ALoopStart: TTSNode): string;
var
  LCounter: Extended;
  LLoop   : Extended;
begin
  var LKnown: Boolean:= AUnit.ConstValue(ACounterStart, LCounter) and AUnit.ConstValue(ALoopStart, LLoop);
  if (AUnit.Key(ACounterStart) = AUnit.Key(ALoopStart)) or (LKnown and SameValue(LCounter, LLoop)) then Exit('equal to ' + ALoopVar);
  if not LKnown or (Abs(LCounter - LLoop) > MaxInt) then Exit(Format('%s + (%s) - (%s)', [ALoopVar, AUnit.Text(ACounterStart), AUnit.Text(ALoopStart)]));
  Result:= Format('%s %s %d', [ALoopVar, if LCounter > LLoop then '+' else '-', Abs(Round(LCounter - LLoop))]);
end;

{ True when only AStatement changes ALowName in the loop body, so every pass raises it exactly once. }
function IsOnlyChange(AUnit: TBugShapeUnit; const ABody, AStatement: TTSNode; const ALowName: string): Boolean;
begin
  for var LOther: TTSNode in TModern.Statements(ABody) do
    if (LOther.StartByte <> AStatement.StartByte) and MayChange(AUnit, LOther, ALowName) then Exit(False);
  Result:= True;
end;

{ True when the loop runs over whole numbers: an enumeration variable is no substitute for a counter. }
function RunsOverNumbers(AUnit: TBugShapeUnit; const AHead: TTSNode): Boolean;
var
  LStart: Extended;
begin
  var LType: string:= AUnit.LocalType(TModern.Assigned(AHead));
  Result:= MatchText(LType, COUNTER_TYPES) or ((LType = '') and AUnit.ConstValue(AHead.ChildByField(F_RIGHT), LStart));
end;

{ Checks one loop. }
function CheckLoop(AUnit: TBugShapeUnit; const ALoop: TTSNode): TArray<TModernHit>;
begin
  Result:= nil;
  var LParts: TArray<TTSNode>:= TModern.Parts(ALoop);
  if (Length(LParts) <= IDX_DIRECTION) or (LParts[IDX_HEAD].NodeType <> N_ASSIGN) or (LParts[IDX_DIRECTION].NodeType <> 'kTo') then Exit;
  var LVar: TTSNode:= TModern.Assigned(LParts[IDX_HEAD]);
  var LBody: TTSNode:= LParts[High(LParts)];
  if (not TModern.IsName(LVar)) or not RunsOverNumbers(AUnit, LParts[IDX_HEAD]) or (TModern.CountName(AUnit, LBody, 'continue') > 0) or TModern.InWith(ALoop) then Exit;
  for var LStatement: TTSNode in TModern.Statements(LBody) do
  begin
    var LCounter: TTSNode:= RaisedByOne(AUnit, LStatement);
    { a pointer that walks along with the loop is a different idiom }
    if LCounter.IsNull or not MatchText(AUnit.LocalType(LCounter), COUNTER_TYPES) then Continue;
    var LName: string:= AUnit.Key(LCounter);
    if (LName = AUnit.Key(LVar)) or not IsOnlyChange(AUnit, LBody, LStatement, LName) or ReadAfter(AUnit, ALoop, LName) then Continue;
    var LStart: TTSNode:= StartValue(AUnit, ALoop, LName);
    if LStart.IsNull then Continue;
    Result:= Result + [TModern.Hit(AUnit, RULE_HAND_KEPT_COUNTER, MODERN_SEVERITY, LStatement,
      Format(MSG, [AUnit.Text(LCounter), AUnit.Text(LVar), Distance(AUnit, AUnit.Text(LVar), LStart, LParts[IDX_HEAD].ChildByField(F_RIGHT))]))];
  end;
end;

function CheckLoopCounter(AUnit: TBugShapeUnit): TArray<TModernHit>;
begin
  Result:= nil;
  for var LLoop: TTSNode in AUnit.Nodes('for') do Result:= Result + CheckLoop(AUnit, LLoop);
end;

end.
