unit DRagLint.V210.LoopJumps;

{ Rule multiple-loop-jumps (Sonar S135): a loop with several Break or Continue statements. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: a loop with more than one Break, Continue or Exit.</summary>
  RULE_MULTIPLE_LOOP_JUMPS = 'multiple-loop-jumps';

/// <summary>Finds loops (for, for-in, while, repeat) that hold more than one Break or Continue statement.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per loop, on the loop. The count covers the loop body without nested loops and nested routines:
/// a jump inside an inner loop belongs to the inner loop. A name behind a dot (`Obj.Exit`) is no jump.</returns>
/// <remarks>Style rule, OFF by default (Sonar S135).</remarks>
function CheckLoopJumps(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  ;

const
  LOOP_TYPES: array[0..3] of string = ('for', 'foreach', 'while', 'repeat');
  SCOPE_TYPES: array[0..3] of string = ('defProc', 'lambda', 'anonymousMethod', 'declProc');
  JUMP_NAMES: array[0..1] of string = ('break', 'continue');
  MAX_JUMPS = 1;
  MSG_JUMPS = 'This loop has %d Break or Continue statements; more than one way out or back makes it hard to follow';

{ True for a bare Break or Continue statement. Exit is no jump of the loop: Sonar S135 does not count it. }
function IsJump(AUnit: TBugShapeUnit; const ANode: TTSNode): Boolean;
begin
  Result:= (ANode.NodeType = 'identifier') and MatchStr(AUnit.Key(ANode), JUMP_NAMES)
    and MatchStr(ANode.Parent.NodeType, ['statement', 'exprCall']);
end;

{ The statement node behind ANode: a `statement` / `exprCall` wrapper around one child is looked through. }
function Unwrapped(const ANode: TTSNode): TTSNode;
begin
  Result:= ANode;
  while MatchStr(Result.NodeType, ['statement', 'exprCall']) and (Result.NamedChildCount = 1) do Result:= Result.NamedChild(0);
end;

{ True for a keyword token node (kBegin, kEnd, ...): it is no statement. }
function IsKeywordNode(const ANode: TTSNode): Boolean;
begin
  Result:= (Length(ANode.NodeType) > 1) and (ANode.NodeType[1] = 'k') and CharInSet(ANode.NodeType[2], ['A'..'Z']);
end;

{ True for a flat guard clause `if Cond then Break;` / `if Cond then Continue;` (no else, the jump is the whole branch). }
function IsGuard(AUnit: TBugShapeUnit; const ANode: TTSNode): Boolean;
begin
  Result:= False;
  if ANode.NodeType <> 'if' then Exit;
  var LLast: TTSNode:= Unwrapped(ANode.NamedChild(ANode.NamedChildCount - 1));
  Result:= (not LLast.IsNull) and IsJump(AUnit, LLast);
end;

{ Jumps under ANode that belong to the loop whose body this is; nested loops and routines are not entered.
  Guard clauses at the top of a block (before its first other statement; plain assignments between them do not end that run) are not counted. }
function CountJumps(AUnit: TBugShapeUnit; const ANode: TTSNode): Integer;
begin
  Result:= 0;
  if ANode.IsNull then Exit;
  if IsJump(AUnit, ANode) then Exit(1);
  if MatchStr(ANode.NodeType, LOOP_TYPES) or MatchStr(ANode.NodeType, SCOPE_TYPES) then Exit;
  var LLeading: Boolean:= not MatchStr(ANode.NodeType, ['if', 'ifElse']);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
  begin
    var LChild: TTSNode:= ANode.NamedChild(I);
    if (LChild.NodeType = 'comment') or IsKeywordNode(LChild) then Continue;
    if LLeading and IsGuard(AUnit, Unwrapped(LChild)) then Continue;
    { a plain assignment (P:= Pos(..)) between guards is part of the filter chain, not work: it holds no jump (FPFIX25-2) }
    if LLeading and (Unwrapped(LChild).NodeType = 'assignment') then Continue;
    LLeading:= False;
    Inc(Result, CountJumps(AUnit, LChild));
  end;
end;

function CheckLoopJumps(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  for var LType: string in LOOP_TYPES do
    for var LLoop: TTSNode in AUnit.Nodes(LType) do
    begin
      var LCount: Integer:= 0;
      for var I: Integer:= 0 to LLoop.NamedChildCount - 1 do Inc(LCount, CountJumps(AUnit, LLoop.NamedChild(I)));
      if LCount > MAX_JUMPS then Result:= Result + [AUnit.Finding(RULE_MULTIPLE_LOOP_JUMPS, LLoop, Format(MSG_JUMPS, [LCount]))];
    end;
end;

end.
