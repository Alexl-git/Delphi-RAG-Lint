unit DRagLint.V290.LocalShapes;

{ Four shapes that one parse tree answers: and / or without brackets, the same call twice in a row, goto into a loop, and an
  inline routine whose body comes too late for a call above it. No index is needed. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: `A or B and C` without brackets.</summary>
  RULE_MIXED_AND_OR = 'mixed-and-or-without-brackets';
  /// <summary>Rule id: the same call statement twice in a row.</summary>
  RULE_CALL_TWICE = 'same-call-twice-in-a-row';
  /// <summary>Rule id: a goto whose label stands inside a loop the goto is not in.</summary>
  RULE_GOTO_INTO_LOOP = 'goto-into-loop';
  /// <summary>Rule id: an inline routine called above its body.</summary>
  RULE_INLINE_TOO_LATE = 'inline-body-after-call';

/// <summary>Finds conditions where an `and` without brackets is an operand of an `or`.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per condition, on the first such `and`. Silent when nothing shows that the operands are Boolean: and / or also
/// work on bits.</returns>
function CheckMixedAndOr(AUnit: TBugShapeUnit): TArray<TLintFinding>;

/// <summary>Finds two equal call statements in a row whose second one can only repeat the first.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per pair, on the second call. Only for names that load, assign, clear, open, close or free something; a call that
/// moves on, adds or reads (Next, Add, Read) does something new each time and is silent, as is a pair with a comment or a compiler
/// directive between or behind the calls.</returns>
function CheckCallTwice(AUnit: TBugShapeUnit): TArray<TLintFinding>;

/// <summary>Finds a goto to a label inside a for, while or repeat loop that the goto itself is not in.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per goto.</returns>
function CheckGotoIntoLoop(AUnit: TBugShapeUnit): TArray<TLintFinding>;

/// <summary>Finds inline routines with a body below a call in the same unit.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per routine, on the first call above its body. A method counts for calls from methods of its own class, without a
/// receiver or with Self. Silent for a name that the unit declares more than once, and for a virtual method.</returns>
/// <remarks>Measured with the 64-bit compiler of Delphi 13: such a call stays a call, with no hint or warning.</remarks>
function CheckInlineTooLate(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , TreeSitter
  ;

const
  N_BINARY = 'exprBinary';
  N_CALL   = 'exprCall';
  N_DOT    = 'exprDot';
  N_IDENT  = 'identifier';
  N_LABEL  = 'label';
  N_GOTO   = 'goto';
  N_ROUTINE   = 'defProc';
  N_STATEMENT = 'statement';
  N_ATTRIBUTE = 'procAttribute';
  F_ENTITY = 'entity';
  F_HEADER = 'header';
  F_NAME   = 'name';
  F_LHS    = 'lhs';
  F_RHS    = 'rhs';
  K_AND = 'kAnd';
  K_OR  = 'kOr';
  COMPARISONS: array[0..7] of string = ('kEq', 'kNeq', 'kLt', 'kLte', 'kGt', 'kGte', 'kIn', 'kIs');
  LOOPS: array[0..3] of string = ('for', 'foreach', 'while', 'repeat');
  LATE_BOUND: array[0..3] of string = ('kVirtual', 'kDynamic', 'kOverride', 'kAbstract');
  { First words of routines that bring something into a state: the second call finds that state already. }
  { Not Set..: SetTab adds a tab with each call. Not Enable.. / Disable.. / Show..: EnableControls counts, ShowMessage shows again. }
  STATE_WORDS: array[0..15] of string = ('load', 'assign', 'clear', 'free', 'open', 'close', 'init', 'initialize', 'copy', 'save', 'sort', 'reset',
    'update', 'refresh', 'register', 'validate');
  MSG_MIXED = 'and binds tighter than or: this reads as %s. Put the brackets there, or around the or when that was meant';
  MSG_TWICE = '%s stands twice in a row with the same arguments: one of the two is too much, or one was meant for something else';
  MSG_GOTO  = 'goto %s jumps into the %s loop of line %d from outside: its counter or condition is not set. Move the label in front of the loop';
  MSG_INLINE = '%s is inline, but its body starts in line %d, below this call: the compiler makes a normal call here and does not report it. ' +
    'Move the body above its first call';
  SHOWN_CHARS = 60;

{ Every node of one type under ANode, in source order. }
procedure CollectNodes(const ANode: TTSNode; const AType: string; AInto: TList<TTSNode>);
begin
  if ANode.NodeType = AType then AInto.Add(ANode);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do CollectNodes(ANode.NamedChild(I), AType, AInto);
end;

function NodesUnder(const ANode: TTSNode; const AType: string): TArray<TTSNode>;
begin
  var LFound: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    CollectNodes(ANode, AType, LFound);
    Result:= LFound.ToArray;
  finally
    LFound.Free;
  end;
end;

{ ---- mixed-and-or-without-brackets ---- }

function IsOperation(const ANode: TTSNode; const AOperator: string): Boolean;
begin
  Result:= (not ANode.IsNull) and (ANode.NodeType = N_BINARY) and (TBugShapeUnit.Op(ANode) = AOperator);
end;

{ The operands of the and / or chain are Boolean, not bits: one of them is a comparison or a Boolean variable, or the chain is the
  condition of a statement. }
function WorksOnBooleans(AUnit: TBugShapeUnit; const ANode: TTSNode): Boolean;
begin
  var LNode: TTSNode:= TBugShapeUnit.Strip(ANode);
  if LNode.IsNull then Exit(False);
  if IsOperation(LNode, K_AND) or IsOperation(LNode, K_OR) then
    Exit(WorksOnBooleans(AUnit, LNode.ChildByField(F_LHS)) or WorksOnBooleans(AUnit, LNode.ChildByField(F_RHS)));
  if LNode.NodeType = 'exprUnary' then Exit(WorksOnBooleans(AUnit, LNode.ChildByField('operand')));
  Result:= MatchStr(TBugShapeUnit.Op(LNode), COMPARISONS) or SameText(AUnit.TypeOf(LNode), 'Boolean');
end;

function IsCondition(const ANode: TTSNode): Boolean;
begin
  var LParent: TTSNode:= ANode.Parent;
  while (not LParent.IsNull) and ((LParent.NodeType = 'exprParens') or IsOperation(LParent, K_AND)) do LParent:= LParent.Parent;
  Result:= (not LParent.IsNull) and MatchStr(LParent.NodeType, ['if', 'ifElse', 'while', 'repeat']);
end;

{ The first and under the or chain ANode that has no brackets; a null node when there is none. }
function BareAnd(const ANode: TTSNode): TTSNode;
begin
  for var LField: string in [F_LHS, F_RHS] do
  begin
    var LSide: TTSNode:= ANode.ChildByField(LField);
    if IsOperation(LSide, K_AND) then Exit(LSide);
    if IsOperation(LSide, K_OR) then
    begin
      Result:= BareAnd(LSide);
      if not Result.IsNull then Exit;
    end;
  end;
  Result:= Default(TTSNode);
end;

function Shortened(const AText: string): string;
begin
  Result:= string.Join(' ', AText.Split([' ', #9, #10, #13], TStringSplitOptions.ExcludeEmpty));
  if Length(Result) > SHOWN_CHARS then Result:= Result.Substring(0, SHOWN_CHARS) + ' ..';
end;

function CheckMixedAndOr(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  for var LNode: TTSNode in AUnit.Nodes(N_BINARY) do
  begin
    if not IsOperation(LNode, K_OR) or IsOperation(LNode.Parent, K_OR) then Continue;
    var LAnd: TTSNode:= BareAnd(LNode);
    if LAnd.IsNull or not (IsCondition(LNode) or WorksOnBooleans(AUnit, LNode)) then Continue;
    Result:= Result + [AUnit.Finding(RULE_MIXED_AND_OR, LAnd, Format(MSG_MIXED,
      [if LAnd.StartByte = LNode.StartByte then '(' + Shortened(AUnit.Text(LAnd)) + ') or ..' else '.. or (' + Shortened(AUnit.Text(LAnd)) + ')']))];
  end;
end;

{ ---- same-call-twice-in-a-row ---- }

{ The name of the routine a call statement calls; '' for any other statement. }
function CalledName(AUnit: TBugShapeUnit; const AStatement: TTSNode): string;
begin
  if AStatement.IsNull or (AStatement.NodeType <> N_STATEMENT) or (AStatement.NamedChildCount <> 1) then Exit('');
  var LCall: TTSNode:= AStatement.NamedChild(0);
  if LCall.NodeType = N_CALL then LCall:= LCall.ChildByField(F_ENTITY);
  if LCall.IsNull then Exit('');
  if LCall.NodeType = N_DOT then LCall:= LCall.ChildByField(F_RHS);
  Result:= if (not LCall.IsNull) and (LCall.NodeType = N_IDENT) then AUnit.Text(LCall) else '';
end;

{ LoadFromFile, open_db and Close start with a state word; Opening and Loader do not. }
function BringsIntoState(const AName: string): Boolean;
begin
  Result:= False;
  for var LWord: string in STATE_WORDS do
    if StartsText(LWord, AName) and ((Length(AName) = Length(LWord)) or CharInSet(AName[Length(LWord) + 1], ['A'..'Z', '0'..'9', '_'])) then Exit(True);
end;

{ An argument that is itself a call can give another value the second time. }
function HasInnerCall(const AStatement: TTSNode): Boolean;
begin
  Result:= Length(NodesUnder(AStatement, N_CALL)) > 1;
end;

function CheckCallTwice(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  for var LFirst: TTSNode in AUnit.Nodes(N_STATEMENT) do
  begin
    var LName: string:= CalledName(AUnit, LFirst);
    if (LName = '') or not BringsIntoState(LName) then Continue;
    var LSecond: TTSNode:= LFirst.NextNamedSibling;
    if (CalledName(AUnit, LSecond) = '') or (AUnit.Text(LFirst) <> AUnit.Text(LSecond)) then Continue;
    if AUnit.TextAfter(LSecond).Contains('//') or AUnit.TextAfter(LSecond).Contains('{') or HasInnerCall(LFirst) then Continue;
    Result:= Result + [AUnit.Finding(RULE_CALL_TWICE, LSecond, Format(MSG_TWICE, [LName]))];
  end;
end;

{ ---- goto-into-loop ---- }

function CheckGotoIntoLoop(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  if not AUnit.SourceHas(N_GOTO) then Exit;
  for var LRoutine: TTSNode in AUnit.Nodes(N_ROUTINE) do
  begin
    var LGotos: TArray<TTSNode>:= NodesUnder(LRoutine, N_GOTO);
    if LGotos = nil then Continue;
    for var LLabel: TTSNode in NodesUnder(LRoutine, N_LABEL) do
    begin
      if not (TBugShapeUnit.Routine(LLabel) = LRoutine) then Continue;
      var LLoop: TTSNode:= LLabel.Parent;
      while not (LLoop = LRoutine) and not MatchStr(LLoop.NodeType, LOOPS) do LLoop:= LLoop.Parent;
      if LLoop = LRoutine then Continue;
      for var LGoto: TTSNode in LGotos do
        if (LGoto.NamedChildCount > 1) and (AUnit.Key(LGoto.NamedChild(1)) = AUnit.Key(LLabel.NamedChild(0))) and
          ((LGoto.StartByte < LLoop.StartByte) or (LGoto.StartByte >= LLoop.EndByte)) then
          Result:= Result + [AUnit.Finding(RULE_GOTO_INTO_LOOP, LGoto, Format(MSG_GOTO,
            [AUnit.Text(LLabel.NamedChild(0)), if LLoop.NodeType = 'foreach' then 'for' else LLoop.NodeType, TBugShapeUnit.LineOf(LLoop)]))];
    end;
  end;
end;

{ ---- inline-body-after-call ---- }

{ A declaration of the unit is marked inline and is bound at compile time. }
function IsInline(const AHeader: TTSNode): Boolean;
begin
  Result:= False;
  for var I: Integer:= 0 to AHeader.NamedChildCount - 1 do
  begin
    var LPart: TTSNode:= AHeader.NamedChild(I);
    if (LPart.NodeType <> N_ATTRIBUTE) or (LPart.NamedChildCount = 0) then Continue;
    if LPart.NamedChild(0).NodeType = 'kInline' then Result:= True;
    if MatchStr(LPart.NamedChild(0).NodeType, LATE_BOUND) then Exit(False);
  end;
end;

{ `foo` for a routine, `tbar.foo` for a method, whether AHeader is its declaration in the class or the head of its body. }
function RoutineKey(AUnit: TBugShapeUnit; const AHeader: TTSNode): string;
begin
  Result:= AUnit.Key(AHeader.ChildByField(F_NAME));
  if Result.Contains('.') then Exit;
  var LOwner: TTSNode:= AHeader.Parent;
  while (not LOwner.IsNull) and (LOwner.NodeType <> 'declClass') and (LOwner.NodeType <> N_ROUTINE) do LOwner:= LOwner.Parent;
  if (not LOwner.IsNull) and (LOwner.NodeType = 'declClass') then Result:= AUnit.ClassKey(LOwner) + '.' + Result;
end;

{ The key of the routine that a call reaches: a plain name, or a method of the class whose method holds the call. }
function CalleeKey(AUnit: TBugShapeUnit; const AIdent: TTSNode; ABodies: TDictionary<string, TTSNode>): string;
begin
  Result:= AUnit.Key(AIdent);
  var LOuter: TTSNode:= TBugShapeUnit.OuterRoutine(AIdent);
  if LOuter.IsNull then Exit;
  var LCaller: string:= AUnit.Key(LOuter.ChildByField(F_HEADER).ChildByField(F_NAME));
  var LMethod: string:= LCaller.Substring(0, LCaller.LastIndexOf('.') + 1) + Result;
  if ABodies.ContainsKey(LMethod) then Result:= LMethod;
end;

{ AIdent stands where a routine is called: not a declaration, not a member of another object. }
function IsCallPlace(AUnit: TBugShapeUnit; const AIdent: TTSNode): Boolean;
begin
  var LParent: TTSNode:= AIdent.Parent;
  if LParent.NodeType = N_DOT then Exit((LParent.ChildByField(F_RHS) = AIdent) and (AUnit.Key(LParent.ChildByField(F_LHS)) = 'self'));
  Result:= not MatchStr(LParent.NodeType, ['declProc', 'declArg', 'declVar', 'typeref', 'genericDot', 'genericTpl']) and not AUnit.IsLocalName(AIdent);
end;

function CheckInlineTooLate(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  if not AUnit.SourceHas('inline') then Exit;
  var LCount: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  var LBodies: TDictionary<string, TTSNode>:= TDictionary<string, TTSNode>.Create;
  var LInline: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var LHeader: TTSNode in AUnit.Nodes('declProc') do
      if IsInline(LHeader) then LInline.AddOrSetValue(RoutineKey(AUnit, LHeader), True);
    if LInline.Count = 0 then Exit;
    for var LRoutine: TTSNode in AUnit.Nodes(N_ROUTINE) do
    begin
      var LKey: string:= RoutineKey(AUnit, LRoutine.ChildByField(F_HEADER));
      var LSeen: Integer;
      if not LCount.TryGetValue(LKey, LSeen) then LSeen:= 0;
      LCount.AddOrSetValue(LKey, LSeen + 1);
      LBodies.AddOrSetValue(LKey, LRoutine);
    end;
    for var LRoutine: TTSNode in AUnit.Nodes(N_ROUTINE) do
    begin
      if not TBugShapeUnit.Routine(LRoutine).IsNull then Continue;  // its code belongs to the outer one
      for var LIdent: TTSNode in NodesUnder(LRoutine, N_IDENT) do
      begin
        var LBody: TTSNode;
        var LKey: string:= CalleeKey(AUnit, LIdent, LBodies);
        if not LInline.ContainsKey(LKey) or not LBodies.TryGetValue(LKey, LBody) or (LCount[LKey] <> 1) then Continue;
        if (LIdent.StartByte >= LBody.StartByte) or not IsCallPlace(AUnit, LIdent) then Continue;
        Result:= Result + [AUnit.Finding(RULE_INLINE_TOO_LATE, LIdent, Format(MSG_INLINE, [AUnit.Text(LIdent), TBugShapeUnit.LineOf(LBody)]))];
        LInline.Remove(LKey);  // one finding per routine
      end;
    end;
  finally
    LInline.Free;
    LBodies.Free;
    LCount.Free;
  end;
end;

end.
