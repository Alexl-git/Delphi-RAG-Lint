unit DRagLint.V210.ManualMinMax;

{ Rule manual-min-max. An if statement or if expression that picks the smaller or larger of two numbers, or keeps a number
  between two bounds, spelled out where System.Math has Min, Max and EnsureRange. }

interface

uses
  DRagLint.V210.BugShape.Support
  , DRagLint.V210.Modern.Support // dl:unit DRagLint.V210.Modern.Support accepted -- the shared category / severity consts of this rule family are declared once there
  ;

const
  /// <summary>Rule id: hand-written Min, Max or EnsureRange.</summary>
  RULE_MANUAL_MIN_MAX = 'manual-min-max';

/// <summary>Finds if statements and if expressions that are a Min, Max or EnsureRange.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One hit per outermost if. Silent unless the operands are proven numbers. Fixable only when every operand is an
/// Integer or Int64 local of one type or a whole constant, and, for EnsureRange, the bounds are constants in order: with a
/// floating-point NaN the two forms differ, and EnsureRange with swapped bounds differs too.</returns>
function CheckManualMinMax(AUnit: TBugShapeUnit): TArray<TModernHit>;

implementation

uses
  DRagLint.Analysis.Cfg,
  DRagLint.Core.DelphiName,
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , System.RegularExpressions
  , TreeSitter
  ;

const
  N_EXPR = 'exprIf';
  N_IF = 'if';
  N_IF_ELSE = 'ifElse';
  N_ASSIGN = 'assignment';
  F_LEFT = 'lhs';
  F_RIGHT = 'rhs';
  MATH_UNIT = 'System.Math';
  MIN_NAME = 'Min';
  MAX_NAME = 'Max';
  IF_ELSE_PARTS = 6;     { if, condition, then, A, else, B }
  IDX_COND = 1;
  IDX_THEN = 3;
  IDX_ELSE = 5;
  FIX_TYPES: array[0..1] of string = ('integer', 'int64');
  MSG_PICK = 'This if is %s(%s, %s): the call says which of the two is kept';
  MSG_CLAMP = 'This if keeps %s between %s and %s: EnsureRange(%0:s, %1:s, %2:s) says so (it expects %1:s <= %2:s)';
  { 2.4 DLAUTOFIX24: the --fix possible_reason of a hit without a fix (the codes of DRagLint.Lint.FixTier) }
  REASON_NAN_SEMANTICS = 'nan-semantics';        { a floating operand: Min / Max differ from the if on a NaN }
  REASON_UNORDERED_BOUNDS = 'unordered-bounds';  { EnsureRange bounds not proven Lo <= Hi }
  REASON_INLINE_ROUTINE = 'inline-routine';      { other units expand the routine and would need System.Math: H2443 }
  REASON_OPERAND_TYPE = 'operand-type';          { an operand not proven an Integer / Int64 local or a whole constant }
  FLOAT_TYPES: array[0..6] of string = ('double', 'single', 'extended', 'real', 'currency', 'comp', 'tdatetime');

type
  { One level of a choice: `if Left op Right then First else Second`. Second is null when there is no else. }
  TChoice = record
    Less  : Boolean;    { op is < or <= }
    Left  : TTSNode;
    Right : TTSNode;
    First : TTSNode;
    Second: TTSNode;
    Nested: TTSNode;    { the if in the else branch; null when the else branch is a value }
    Target: TTSNode;    { the assigned variable; null for an if expression }
  end;

  { A choice read as a call of Min or Max. }
  TPick = record
    Name : string;      { Min or Max }
    Kept : TTSNode;     { the operand the then branch does not return }
    Bound: TTSNode;     { the operand the then branch returns }
  end;

{ The single plain assignment of a branch; a null node when the branch does anything else. }
function OnlyAssignment(const ABranch: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  var LStatements: TArray<TTSNode>:= TModern.Statements(ABranch);
  if (Length(LStatements) = 1) and (LStatements[0].NodeType = N_ASSIGN) and (TBugShapeUnit.Op(LStatements[0]) = 'kAssign') then
    Result:= LStatements[0];
end;

{ Reads the two branches of an if statement into AChoice. }
function ReadBranches(AUnit: TBugShapeUnit; const AKind: string; const AParts: TArray<TTSNode>; var AChoice: TChoice): Boolean;
begin
  var LAssign: TTSNode:= OnlyAssignment(AParts[IDX_THEN]);
  if LAssign.IsNull then Exit(False);
  AChoice.Target:= LAssign.ChildByField(F_LEFT);
  AChoice.First:= TBugShapeUnit.Strip(LAssign.ChildByField(F_RIGHT));
  if Length(AParts) < IF_ELSE_PARTS then Exit(AKind = N_IF);
  var LElse: TArray<TTSNode>:= TModern.Statements(AParts[IDX_ELSE]);
  if Length(LElse) <> 1 then Exit(False);
  if MatchStr(LElse[0].NodeType, [N_IF, N_IF_ELSE]) then
  begin
    AChoice.Nested:= LElse[0];
    Exit(True);
  end;
  LAssign:= OnlyAssignment(AParts[IDX_ELSE]);
  if LAssign.IsNull or (AUnit.Key(LAssign.ChildByField(F_LEFT)) <> AUnit.Key(AChoice.Target)) then Exit(False);
  AChoice.Second:= TBugShapeUnit.Strip(LAssign.ChildByField(F_RIGHT));
  Result:= True;
end;

{ Reads one if statement or if expression; False when it is no choice between two values. }
function ReadChoice(AUnit: TBugShapeUnit; const ANode: TTSNode; out AChoice: TChoice): Boolean;
begin
  AChoice:= Default(TChoice);
  if IsElseOfCase(ANode) then Exit(False);
  var LParts: TArray<TTSNode>:= TModern.Parts(ANode);
  if Length(LParts) <= IDX_THEN then Exit(False);
  var LCond: TTSNode:= TBugShapeUnit.Strip(LParts[IDX_COND]);
  var LOp: string:= TBugShapeUnit.Op(LCond);
  if (LCond.NodeType <> 'exprBinary') or not MatchStr(LOp, ['kLt', 'kLte', 'kGt', 'kGte']) then Exit(False);
  AChoice.Less:= (LOp = 'kLt') or (LOp = 'kLte');
  AChoice.Left:= TBugShapeUnit.Strip(LCond.ChildByField(F_LEFT));
  AChoice.Right:= TBugShapeUnit.Strip(LCond.ChildByField(F_RIGHT));
  if ANode.NodeType <> N_EXPR then Exit(ReadBranches(AUnit, ANode.NodeType, LParts, AChoice));
  if Length(LParts) < IF_ELSE_PARTS then Exit(False);
  AChoice.First:= TBugShapeUnit.Strip(LParts[IDX_THEN]);
  AChoice.Second:= TBugShapeUnit.Strip(LParts[IDX_ELSE]);
  if AChoice.Second.NodeType = N_EXPR then AChoice.Nested:= AChoice.Second;
  Result:= True;
end;

{ `if Kept op Bound then Bound ..` as Min or Max; False for anything else. }
function ReadPick(AUnit: TBugShapeUnit; const AChoice: TChoice; out APick: TPick): Boolean;
begin
  APick:= Default(TPick);
  var LFirst: string:= AUnit.Key(AChoice.First);
  var LLeft: string:= AUnit.Key(AChoice.Left);
  var LRight: string:= AUnit.Key(AChoice.Right);
  if LLeft = LRight then Exit(False);
  var LTakesLeft: Boolean:= LFirst = LLeft;
  if not LTakesLeft and (LFirst <> LRight) then Exit(False);
  APick.Name:= if AChoice.Less = LTakesLeft then MIN_NAME else MAX_NAME;
  APick.Bound:= if LTakesLeft then AChoice.Left else AChoice.Right;
  APick.Kept:= if LTakesLeft then AChoice.Right else AChoice.Left;
  Result:= True;
end;

{ What the if yields when the then branch is not taken: the else value, or the target, which keeps its own. }
function RestKey(AUnit: TBugShapeUnit; const AChoice: TChoice): string;
begin
  Result:= if AChoice.Second.IsNull then AUnit.Key(AChoice.Target) else AUnit.Key(AChoice.Second);
end;

{ True when all nodes are proven numbers and at least one of them is not a constant. }
function AreNumbers(AUnit: TBugShapeUnit; const ANodes: array of TTSNode): Boolean;
var
  LValue: Extended;
begin
  Result:= False;
  for var LNode: TTSNode in ANodes do
    if AUnit.IsNumber(LNode) then Result:= True
    else if not AUnit.ConstValue(LNode, LValue) then Exit(False);
end;

{ True when all operands are locals of one of the FIX_TYPES, the same for all, or whole constants. }
function SameWholeLocals(AUnit: TBugShapeUnit; const ANodes: array of TTSNode): Boolean;
var
  LValue: Extended;
begin
  var LType: string:= '';
  for var LNode: TTSNode in ANodes do
  begin
    if AUnit.ConstValue(LNode, LValue) then
    begin
      if (Frac(LValue) <> 0) or (LValue < Low(Integer)) or (LValue > High(Integer)) then Exit(False);
      Continue;
    end;
    if not TModern.IsName(LNode) then Exit(False);
    var LOwn: string:= AUnit.LocalType(LNode).ToLower;
    if not MatchStr(LOwn, FIX_TYPES) or ((LType <> '') and (LOwn <> LType)) then Exit(False);
    LType:= LOwn;
  end;
  Result:= LType <> '';
end;

{ Why SameWholeLocals refused ANodes: nan-semantics when an operand is a floating local or a fractional constant,
  operand-type otherwise. }
function OperandReason(AUnit: TBugShapeUnit; const ANodes: array of TTSNode): string;
var
  LValue: Extended;
begin
  for var LNode: TTSNode in ANodes do
    if AUnit.ConstValue(LNode, LValue) then
    begin
      if Frac(LValue) <> 0 then Exit(REASON_NAN_SEMANTICS);
    end
    else if MatchStr(AUnit.LocalType(LNode).ToLower, FLOAT_TYPES) then Exit(REASON_NAN_SEMANTICS);
  Result:= REASON_OPERAND_TYPE;
end;

{ Does the interface part declare the routine of ANode, or one of its name, as inline? }
function IsExpandedElsewhere(AUnit: TBugShapeUnit; const ANode: TTSNode): Boolean;

  function NameOf(const ADecl: TTSNode): string;
  begin
    var LParts: TArray<string>:= AUnit.Text(ADecl.ChildByField('name')).ToLower.Split(['.']);
    Result:= if LParts = nil then '' else LParts[High(LParts)];
  end;

begin
  Result:= False;
  var LRoutine: TTSNode:= AUnit.OuterRoutine(ANode);
  if LRoutine.IsNull then Exit;
  var LName: string:= NameOf(LRoutine.ChildByField('header'));
  var LInline: TNameRegEx:= TNameRegEx.Create(';\s*inline\b', [roIgnoreCase]);
  for var LDecl: TTSNode in AUnit.Nodes('declProc') do
  begin
    if (NameOf(LDecl) <> LName) or (LDecl.Parent.NodeType = 'defProc') then Continue;
    if LInline.IsMatch(AUnit.Text(LDecl)) then Exit(True);
  end;
end;

{ Attaches the rewrite `Target:= System.Math.<ACall>`, or the bare call for an if expression. The call is qualified, so a
  Min of this unit cannot take it. }
procedure AddFix(AUnit: TBugShapeUnit; var AHit: TModernHit; const ANode, ATarget: TTSNode; const ACall: string);
begin
  if TModern.InWith(ANode) then Exit;
  if (not ATarget.IsNull) and (AUnit.LocalType(ATarget) = '') then Exit;
  if IsExpandedElsewhere(AUnit, ANode) then
  begin
    AHit.Finding.NoFixReason:= REASON_INLINE_ROUTINE;
    Exit;
  end;
  var LNew: string:= MATH_UNIT + '.' + ACall;
  if not ATarget.IsNull then LNew:= AUnit.Text(ATarget) + ':= ' + LNew;
  if AUnit.Text(ANode).EndsWith(';') then LNew:= LNew + ';';
  TModern.Replace(AHit, ANode, LNew, MATH_UNIT);
end;

{ The clamp `if X > Hi then Hi else if X < Lo then Lo [else X]`; False when ANode is none. }
function ReadClamp(AUnit: TBugShapeUnit; const ANode: TTSNode; const AOuter: TChoice; out AHit: TModernHit): Boolean;
var
  LInner    : TChoice;
  LFirst    : TPick;
  LSecond   : TPick;
  LLowValue : Extended;
  LHighValue: Extended;
begin
  AHit:= Default(TModernHit);
  Result:= False;
  if AOuter.Nested.IsNull or not ReadChoice(AUnit, AOuter.Nested, LInner) or not LInner.Nested.IsNull then Exit;
  if not ReadPick(AUnit, AOuter, LFirst) or not ReadPick(AUnit, LInner, LSecond) or (LFirst.Name = LSecond.Name) then Exit;
  if AUnit.Key(LInner.Target) <> AUnit.Key(AOuter.Target) then Exit;
  var LValue: string:= AUnit.Key(LFirst.Kept);
  if (AUnit.Key(LSecond.Kept) <> LValue) or (RestKey(AUnit, LInner) <> LValue) then Exit;
  if not AUnit.IsNumber(LFirst.Kept) or not AreNumbers(AUnit, [LFirst.Kept, LFirst.Bound, LSecond.Bound]) then Exit;
  var LHigh: TTSNode:= if LFirst.Name = MIN_NAME then LFirst.Bound else LSecond.Bound;
  var LLow: TTSNode:= if LFirst.Name = MIN_NAME then LSecond.Bound else LFirst.Bound;
  AHit:= TModern.Hit(AUnit, RULE_MANUAL_MIN_MAX, MODERN_SEVERITY, ANode,
    Format(MSG_CLAMP, [AUnit.Text(LFirst.Kept), AUnit.Text(LLow), AUnit.Text(LHigh)]));
  if not SameWholeLocals(AUnit, [LFirst.Kept, LLow, LHigh]) then AHit.Finding.NoFixReason:= OperandReason(AUnit, [LFirst.Kept, LLow, LHigh])
  else if AUnit.ConstValue(LLow, LLowValue) and AUnit.ConstValue(LHigh, LHighValue) and (LLowValue <= LHighValue) then
    AddFix(AUnit, AHit, ANode, AOuter.Target,
      Format('EnsureRange(%s, %s, %s)', [AUnit.Text(LFirst.Kept), AUnit.Text(LLow), AUnit.Text(LHigh)]))
  else AHit.Finding.NoFixReason:= REASON_UNORDERED_BOUNDS;
  if (not AHit.Fixable) and (AHit.Finding.NoFixReason = '') then AHit.Finding.NoFixReason:= REASON_OPERAND_TYPE;
  Result:= True;
end;

{ A choice between exactly two values; False when ANode is none. }
function ReadMinMax(AUnit: TBugShapeUnit; const ANode: TTSNode; const AChoice: TChoice; out AHit: TModernHit): Boolean;
var
  LPick: TPick;
begin
  AHit:= Default(TModernHit);
  Result:= False;
  if (not AChoice.Nested.IsNull) or not ReadPick(AUnit, AChoice, LPick) or (RestKey(AUnit, AChoice) <> AUnit.Key(LPick.Kept))
      or not AreNumbers(AUnit, [LPick.Kept, LPick.Bound]) then Exit;
  AHit:= TModern.Hit(AUnit, RULE_MANUAL_MIN_MAX, MODERN_SEVERITY, ANode,
    Format(MSG_PICK, [LPick.Name, AUnit.Text(LPick.Kept), AUnit.Text(LPick.Bound)]));
  if SameWholeLocals(AUnit, [LPick.Kept, LPick.Bound]) then
    AddFix(AUnit, AHit, ANode, AChoice.Target, Format('%s(%s, %s)', [LPick.Name, AUnit.Text(LPick.Kept), AUnit.Text(LPick.Bound)]))
  else AHit.Finding.NoFixReason:= OperandReason(AUnit, [LPick.Kept, LPick.Bound]);
  if (not AHit.Fixable) and (AHit.Finding.NoFixReason = '') then AHit.Finding.NoFixReason:= REASON_OPERAND_TYPE;
  Result:= True;
end;

function CheckManualMinMax(AUnit: TBugShapeUnit): TArray<TModernHit>;
var
  LChoice: TChoice;
  LHit   : TModernHit;
begin
  Result:= nil;
  var LInner: TDictionary<Cardinal, Boolean>:= TDictionary<Cardinal, Boolean>.Create;  { the second if of a reported clamp }
  var LPicks: TDictionary<Cardinal, TModernHit>:= TDictionary<Cardinal, TModernHit>.Create;
  try
    for var LKind: string in [N_IF_ELSE, N_EXPR, N_IF] do
      for var LNode: TTSNode in AUnit.Nodes(LKind) do
      begin
        if not ReadChoice(AUnit, LNode, LChoice) then Continue;
        if ReadClamp(AUnit, LNode, LChoice, LHit) then
        begin
          LInner.AddOrSetValue(LChoice.Nested.StartByte, True);
          Result:= Result + [LHit];
        end
        else if ReadMinMax(AUnit, LNode, LChoice, LHit) then LPicks.AddOrSetValue(LNode.StartByte, LHit);
      end;
    for var LPair: TPair<Cardinal, TModernHit> in LPicks do
      if not LInner.ContainsKey(LPair.Key) then Result:= Result + [LPair.Value];
  finally
    LPicks.Free;
    LInner.Free;
  end;
end;

end.
