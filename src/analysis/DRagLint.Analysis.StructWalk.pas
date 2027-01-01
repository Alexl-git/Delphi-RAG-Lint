unit DRagLint.Analysis.StructWalk;

{ 2.7 RULEFIX27. One forward walk over the STATEMENT STRUCTURE of a routine that carries a small state (freed names, known
  conditions). It answers the questions a scan over the siblings of one statement list cannot: what a try..finally, a
  begin..end or an if/else leaves behind, and what an outer condition already decided. The CFG solver (Analysis.DataFlow)
  is the tool for whole-routine must / may facts of LOCALS; this walk also takes fields and unit variables, keeps the
  syntax (which branch, which condition) and costs one pass. }

interface

uses
  System.SysUtils
  , TreeSitter
  ;

type
  /// <summary>Forward walk over statements with a state S; a descendant says what a leaf, a condition and a join do.</summary>
  /// <remarks>S must be a value (a record or a dynamic array that is replaced, never written in place): the walk copies it
  /// at every branch. A loop is walked once, from a state that has already lost everything the loop may write; frees or
  /// facts of a loop body do not leave it, except those of a repeat body without a jump. Nested routines are not entered
  /// (they are no statements); an anonymous method is part of its leaf. Not thread-safe; one instance per routine.</remarks>
  TStructWalk<S> = class abstract
  strict private
    procedure List(const AParent: TTSNode; AFrom: Integer; const AStopAt: string; var AState: S; var AFalls: Boolean);
    function OnlyRaises(const ANode: TTSNode): Boolean;
    function IfStmt(const ANode: TTSNode; var AState: S): Boolean;
    procedure Meet(const AWay: S; var AAfter: S; var AAny: Boolean);
    function CaseStmt(const ANode: TTSNode; var AState: S): Boolean;
    function Handlers(const ANode: TTSNode; AExceptAt: Integer; const ABefore: S; ABodyFalls: Boolean; var AState: S): Boolean;
    function TryStmt(const ANode: TTSNode; var AState: S): Boolean;
    function LoopStmt(const ANode: TTSNode; const AKind: string; var AState: S): Boolean;
    function HasJump(const ANode: TTSNode): Boolean;
  strict protected
    FSrc: TBytes;
    { True: a finally part and the code after a try see the state of the NORMAL way through (what a must-be-a-bug rule
      wants). False: they see only what holds on the exception way too. }
    FNormalWay: Boolean;
    function TextOf(const ANode: TTSNode): string;
    { Any statement or expression without statements of its own: report on it, then apply what it does. }
    procedure Leaf(const ANode: TTSNode; var AState: S); virtual; abstract;
    { The condition of an if / while / until, before a branch is taken. AElseIf: the if is the else part of another one;
      AHasElse: it has an else part itself, one that does more than raise or Assert. }
    procedure Condition(const ACond: TTSNode; AElseIf, AHasElse: Boolean; var AState: S); virtual;
    { What is known in the branch where ACond is ATruth. }
    procedure Assume(const ACond: TTSNode; ATruth: Boolean; var AState: S); virtual;
    { What is known in the arm of a case on ASelector with the labels ALabels. }
    procedure AssumeLabel(const ASelector, ALabels: TTSNode; var AState: S); virtual;
    { The state where two ways meet. }
    function Join(const A, B: S): S; virtual; abstract;
    { The state after `if ACond then ..` without an else: AThen meets the way that skipped it. }
    function JoinNoElse(const ACond: TTSNode; const AThen, ASkipped: S): S; virtual;
    { Drops from AState everything a statement anywhere under ANode may change. }
    procedure ForgetWrites(const ANode: TTSNode; var AState: S); virtual; abstract;
    { Nothing is known any more (label, asm). }
    procedure Reset(var AState: S); virtual; abstract;
    { Around the body of a with. }
    procedure EnterWith(const ANode: TTSNode; var AState: S); virtual;
    procedure LeaveWith(const ANode: TTSNode; const ABefore: S; var AState: S); virtual;
    { Called for each entry of a statement list. }
    procedure EnterEntry(const ANode: TTSNode; ADepth: Integer); virtual;
  strict private
    FDepth   : Integer;
    FSawLabel: Boolean;  { a label was met in the statement that is walked now }
    function ExecKind(const ANode: TTSNode; var AState: S): Boolean;
  strict protected
    { How many statement lists enclose the current statement (the routine body = 1). }
    property Depth: Integer read FDepth;
  public
    /// <summary>Walks one statement.</summary>
    /// <param name="ANode">A statement, a block or a list of statements; null does nothing.</param>
    /// <param name="AState">In: what holds before; out: what holds after.</param>
    /// <returns>False when control never reaches the end of ANode (Exit, raise, Break, Continue, goto, Halt, Abort).</returns>
    function Exec(const ANode: TTSNode; var AState: S): Boolean;
  end;

/// <summary>Does the grammar give an if the else part of the case around it?</summary>
/// <param name="AIfElse">An ifElse node; any other node answers False.</param>
/// <param name="ASrc">The bytes the tree was parsed from.</param>
/// <returns>True when a `;` ends the then part: `case N of 1: if A then if B then X; else Y; end`. Delphi closes both ifs at that
/// `;`, so the else is the one of the case, and nothing may be read from, or written to, it as a branch of the if.</returns>
function IsElseOfCase(const AIfElse: TTSNode; const ASrc: TBytes): Boolean;

/// <summary>Removes the brackets around an expression.</summary>
/// <param name="ANode">Any node.</param>
/// <returns>The first node inside that is not a bracket pair; ANode itself when there is none.</returns>
function InsideParens(const ANode: TTSNode): TTSNode;

implementation

uses
  System.StrUtils
  , DRagLint.Analysis.Cfg
  ;

function IsElseOfCase(const AIfElse: TTSNode; const ASrc: TBytes): Boolean;
begin
  Result:= False;
  if AIfElse.IsNull or (AIfElse.NodeType <> 'ifElse') then Exit;
  var At: Integer:= 0;  { the last byte of the then part that is no blank }
  for var I: Integer:= 0 to AIfElse.ChildCount - 1 do
  begin
    var Kid: TTSNode:= AIfElse.Child(I);
    if Kid.NodeType = 'kElse' then Break;
    if Kid.NodeType <> 'comment' then At:= Integer(Kid.EndByte) - 1;
  end;
  while (At > 0) and (At < Length(ASrc)) and (ASrc[At] <= Ord(' ')) do Dec(At);
  Result:= (At > 0) and (At < Length(ASrc)) and (ASrc[At] = Ord(';'));
end;

function InsideParens(const ANode: TTSNode): TTSNode;
begin
  Result:= ANode;
  while (not Result.IsNull) and (Result.NodeType = 'exprParens') and (Result.NamedChildCount > 0) do Result:= Result.NamedChild(0);
end;

{ The entries of AParent from AFrom up to the keyword AStopAt ('' = all). }
procedure TStructWalk<S>.List(const AParent: TTSNode; AFrom: Integer; const AStopAt: string; var AState: S; var AFalls: Boolean);  // dl:ok boolean-flag-parameter@d88e -- REVIEWED 2026-12-24 RULEFIX27: part of the state that is walked, not a mode
begin
  Inc(FDepth);
  try
    for var I: Integer:= AFrom to AParent.NamedChildCount - 1 do
    begin
      var Kid: TTSNode:= AParent.NamedChild(I);
      if (AStopAt <> '') and (Kid.NodeType = AStopAt) then Break;
      if Kid.NodeType = 'label' then
      begin
        FSawLabel:= True;
        Reset(AState);
        AFalls:= True;   { a goto may arrive here }
      end;
      if not AFalls then Continue;
      EnterEntry(Kid, FDepth);
      AFalls:= Exec(Kid, AState);
    end;
  finally
    Dec(FDepth);
  end;
end;

{ `else raise ..`, `else Assert(False)`, also in a begin..end: the author states that this way cannot happen. }
function TStructWalk<S>.OnlyRaises(const ANode: TTSNode): Boolean;
begin
  if not MatchStr(ANode.NodeType, ['block', 'statements']) then
    Exit((ANode.NodeType = 'raise') or TextOf(ANode).Trim.StartsWith('assert', True));
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    if not (ANode.NamedChild(I).NodeType.StartsWith('k') or (ANode.NamedChild(I).NodeType = 'comment')) then Exit(OnlyRaises(ANode.NamedChild(I)));
  Result:= False;
end;

function TStructWalk<S>.IfStmt(const ANode: TTSNode; var AState: S): Boolean;
var
  Cond     : TTSNode;
  ThenN    : TTSNode;
  ElseN    : TTSNode;
  ThenState: S;
  ElseState: S;
  ThenFalls: Boolean;
  ElseFalls: Boolean;
  IsElse   : Boolean;
begin
  Cond := ANode.ChildByField('condition');
  ThenN:= ANode.ChildByField('then');
  ElseN:= ANode.ChildByField('else');
  { exprIf (the dangling else) need not declare the fields, see Cfg.EmitStmt }
  if Cond.IsNull or ThenN.IsNull then
    for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    begin
      if MatchStr(ANode.NamedChild(I).NodeType, ['kIf', 'kThen', 'kElse', 'comment']) then Continue;
      if Cond.IsNull then Cond:= ANode.NamedChild(I)
      else if ThenN.IsNull then ThenN:= ANode.NamedChild(I)
      else if ElseN.IsNull then ElseN:= ANode.NamedChild(I);
    end;
  if Cond.IsNull then Exit(True);
  var Outer: TTSNode:= ANode.Parent;
  if (not Outer.IsNull) and (Outer.NodeType = 'statement') then Outer:= Outer.Parent;
  IsElse:= False;
  if not Outer.IsNull then
  begin
    var OuterElse: TTSNode:= Outer.ChildByField('else');
    IsElse:= (not OuterElse.IsNull) and (OuterElse.StartByte = ANode.StartByte);
  end;
  Condition(Cond, IsElse, not (ElseN.IsNull or OnlyRaises(ElseN)), AState);
  ThenState:= AState;
  ElseState:= AState;
  Assume(Cond, True, ThenState);
  Assume(Cond, False, ElseState);
  ThenFalls:= Exec(ThenN, ThenState);
  ElseFalls:= ElseN.IsNull or Exec(ElseN, ElseState);
  Result:= ThenFalls or ElseFalls;
  if not ElseFalls then AState:= ThenState
  else if not ThenFalls then AState:= ElseState
  else if ElseN.IsNull then AState:= JoinNoElse(Cond, ThenState, ElseState)
  else AState:= Join(ThenState, ElseState);
end;

{ One more way to the end: AAny tells whether AAfter holds one already. }
procedure TStructWalk<S>.Meet(const AWay: S; var AAfter: S; var AAny: Boolean);  // dl:ok boolean-flag-parameter@20ff -- REVIEWED 2026-12-24 RULEFIX27: part of the state that is walked, not a mode
begin
  if AAny then AAfter:= Join(AAfter, AWay) else AAfter:= AWay;  // dl:ok ifthen-to-if-expression@e5ef -- REVIEWED 2026-12-24 RULEFIX27: dcc64 refuses an if-expression on the type parameter S (E2010)
  AAny:= True;
end;

{ kCase, <selector>, kOf, caseCase*, [ kElse, <statement>* ,] kEnd -- see Cfg.EmitStmt }
function TStructWalk<S>.CaseStmt(const ANode: TTSNode; var AState: S): Boolean;
var
  Selector: TTSNode;
  After   : S;
  AnyFalls: Boolean;
  HasElse : Boolean;
begin
  AnyFalls:= False;
  HasElse := False;
  Selector:= Default(TTSNode);
  After:= AState;
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
  begin
    var Kid: TTSNode:= ANode.NamedChild(I);
    if Kid.NodeType = 'caseCase' then
    begin
      var Arm: S:= AState;
      AssumeLabel(Selector, Kid.ChildByField('label'), Arm);
      if Exec(Kid.ChildByField('body'), Arm) then Meet(Arm, After, AnyFalls);
    end
    else if Kid.NodeType = 'kElse' then
    begin
      HasElse:= True;
      var Arm: S:= AState;
      var Falls: Boolean:= True;
      List(ANode, I + 1, 'kEnd', Arm, Falls);
      if Falls then Meet(Arm, After, AnyFalls);
      Break;
    end
    else if Selector.IsNull and (Kid.NodeType <> 'kCase') and (Kid.NodeType <> 'comment') then
    begin
      Selector:= Kid;
      Leaf(Kid, AState);
    end;
  end;
  if not HasElse then Meet(AState, After, AnyFalls);
  AState:= After;
  Result:= AnyFalls;
end;

{ The ways out of the except part. ABefore: what held before the try and what its body cannot have changed. }
function TStructWalk<S>.Handlers(const ANode: TTSNode; AExceptAt: Integer; const ABefore: S; ABodyFalls: Boolean; var AState: S): Boolean;  // dl:ok boolean-flag-parameter@5f11 -- REVIEWED 2026-12-24 RULEFIX27: part of the state that is walked, not a mode
var
  Seen: Boolean;
begin
  Result:= ABodyFalls;
  Seen  := False;
  for var I: Integer:= AExceptAt + 1 to ANode.NamedChildCount - 1 do
  begin
    var Kid: TTSNode:= ANode.NamedChild(I);
    if not MatchStr(Kid.NodeType, ['statements', 'exceptionHandler', 'exceptionElse']) then Continue;
    Seen:= True;
    var Way: S:= ABefore;
    var Falls: Boolean:= True;
    if Kid.NodeType = 'exceptionHandler' then Falls:= Exec(Kid.ChildByField('body'), Way)
    else List(Kid, 0, '', Way, Falls);
    if ABodyFalls and FNormalWay then ForgetWrites(Kid, AState)
    else if Falls then Meet(Way, AState, Result);
  end;
  if Seen or (ABodyFalls and FNormalWay) then Exit;
  { `except end` swallows everything }
  Meet(ABefore, AState, Result);
end;

function TStructWalk<S>.TryStmt(const ANode: TTSNode; var AState: S): Boolean;
var
  Body     : TTSNode;
  Pessimist: S;
  InFinally: S;
begin
  Body:= ANode.ChildByField('try');
  Pessimist:= AState;
  ForgetWrites(Body, Pessimist);
  Result:= Exec(Body, AState);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
  begin
    if ANode.NamedChild(I).NodeType = 'kExcept' then Exit(Handlers(ANode, I, Pessimist, Result, AState));
    if ANode.NamedChild(I).NodeType <> 'kFinally' then Continue;
    if Result and FNormalWay then InFinally:= AState else InFinally:= Pessimist;  // dl:ok ifthen-to-if-expression@bb3b -- REVIEWED 2026-12-24 RULEFIX27: dcc64 refuses an if-expression on the type parameter S (E2010)
    var Falls: Boolean:= True;
    List(ANode, I + 1, 'kEnd', InFinally, Falls);
    if FNormalWay or not Result then AState:= InFinally
    else
      for var J: Integer:= I + 1 to ANode.NamedChildCount - 1 do ForgetWrites(ANode.NamedChild(J), AState);
    Exit(Result and Falls);
  end;
end;

function TStructWalk<S>.LoopStmt(const ANode: TTSNode; const AKind: string; var AState: S): Boolean;
var
  Cond  : TTSNode;
  Body  : TTSNode;
  Inside: S;
begin
  Result:= True;
  Cond:= ANode.ChildByField('condition');
  Body:= ANode.ChildByField('body');
  if AKind = 'for' then  // dl:ok used-as-enum@5d79 -- REVIEWED 2026-12-24 RULEFIX27: a node type of the grammar
  begin
    Leaf(ANode.ChildByField('start'), AState);
    if not ANode.ChildByField('end').IsNull then Leaf(ANode.ChildByField('end'), AState);
  end
  else if (AKind = 'foreach') and not ANode.ChildByField('iterable').IsNull then Leaf(ANode.ChildByField('iterable'), AState);
  ForgetWrites(ANode, AState);
  Inside:= AState;
  if AKind = 'while' then
  begin
    Condition(Cond, False, False, Inside);
    Assume(Cond, True, Inside);
  end;
  if AKind <> 'repeat' then
  begin
    Exec(Body, Inside);
    Exit;
  end;
  if not Exec(Body, Inside) then Exit;
  Condition(Cond, False, False, Inside);
  if HasJump(Body) then Exit;
  Assume(Cond, True, Inside);
  AState:= Inside;
end;

{ A jump out of the middle of a loop body anywhere under ANode. }
function TStructWalk<S>.HasJump(const ANode: TTSNode): Boolean;
begin
  Result:= False;
  if ANode.IsNull or (ANode.NodeType = 'lambda') then Exit;
  if (ANode.NodeType = 'goto') or MatchStr(StatementKeyword(ANode, FSrc), ['break', 'continue']) then Exit(True);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    if HasJump(ANode.NamedChild(I)) then Exit(True);
end;

function TStructWalk<S>.TextOf(const ANode: TTSNode): string;
begin
  Result:= '';
  if ANode.IsNull or (ANode.EndByte <= ANode.StartByte) or (Integer(ANode.EndByte) > Length(FSrc)) then Exit;
  Result:= Trim(TEncoding.UTF8.GetString(FSrc, Integer(ANode.StartByte), Integer(ANode.EndByte) - Integer(ANode.StartByte)));
end;

procedure TStructWalk<S>.Condition(const ACond: TTSNode; AElseIf, AHasElse: Boolean; var AState: S);
begin
  Leaf(ACond, AState);
end;

procedure TStructWalk<S>.Assume(const ACond: TTSNode; ATruth: Boolean; var AState: S);
begin
  { nothing learned by default }
end;

procedure TStructWalk<S>.AssumeLabel(const ASelector, ALabels: TTSNode; var AState: S);
begin
  { nothing learned by default }
end;

function TStructWalk<S>.JoinNoElse(const ACond: TTSNode; const AThen, ASkipped: S): S;
begin
  Result:= Join(AThen, ASkipped);
end;

procedure TStructWalk<S>.EnterWith(const ANode: TTSNode; var AState: S);
begin
  { a with changes nothing by default }
end;

procedure TStructWalk<S>.LeaveWith(const ANode: TTSNode; const ABefore: S; var AState: S);
begin
  { a with changes nothing by default }
end;

procedure TStructWalk<S>.EnterEntry(const ANode: TTSNode; ADepth: Integer);
begin
  { no interest by default }
end;

{ A goto may enter a loop, a branch or a try at a label inside, past everything that was tested or done on the way there: behind
  such a statement nothing is known (2.9). Behind a label in the same list List has said so already. }
function TStructWalk<S>.Exec(const ANode: TTSNode; var AState: S): Boolean;
begin
  var Before: Boolean:= FSawLabel;
  FSawLabel:= False;
  Result:= ExecKind(ANode, AState);
  if FSawLabel and not MatchStr(ANode.NodeType, ['block', 'statements']) then
  begin
    Reset(AState);
    Result:= True;
  end;
  FSawLabel:= FSawLabel or Before;
end;

function TStructWalk<S>.ExecKind(const ANode: TTSNode; var AState: S): Boolean;  // dl:ok too-many-exit-points@18f3 -- a dispatcher, one exit per statement kind
var
  Kind: string;
begin
  Result:= True;
  if ANode.IsNull then Exit;
  Kind:= ANode.NodeType;
  if (Kind = 'comment') or (Kind = 'label') or ((Length(Kind) > 1) and (Kind[1] = 'k') and CharInSet(Kind[2], ['A'..'Z'])) then Exit;
  if (Kind = 'statement') and (ANode.NamedChildCount = 1) and (ANode.NamedChild(0).NodeType = 'exprIf') then Exit(IfStmt(ANode.NamedChild(0), AState));
  if MatchStr(Kind, ['block', 'statements', 'initialization', 'finalization']) then
  begin
    List(ANode, 0, '', AState, Result);
    Exit;
  end;
  if MatchStr(Kind, ['if', 'ifElse', 'exprIf']) then Exit(IfStmt(ANode, AState));
  if Kind = 'case' then Exit(CaseStmt(ANode, AState));
  if Kind = 'try' then Exit(TryStmt(ANode, AState));
  if MatchStr(Kind, ['while', 'for', 'foreach', 'repeat']) then Exit(LoopStmt(ANode, Kind, AState));
  if Kind = 'with' then
  begin
    var Before: S:= AState;
    var Body: TTSNode:= ANode.ChildByField('body');
    for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
      if (ANode.NamedChild(I).StartByte <> Body.StartByte) and not StartsStr('k', ANode.NamedChild(I).NodeType) then Leaf(ANode.NamedChild(I), AState);
    EnterWith(ANode, AState);
    Result:= Exec(Body, AState);
    LeaveWith(ANode, Before, AState);
    Exit;
  end;
  if Kind = 'asm' then
  begin
    Reset(AState);
    Exit;
  end;
  if Kind = 'goto' then Exit(False);
  Leaf(ANode, AState);
  Result:= not ((Kind = 'raise') or MatchStr(StatementKeyword(ANode, FSrc), ['exit', 'break', 'continue', 'halt', 'abort']));
end;

end.
