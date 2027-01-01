unit DRagLint.V315.ThreadWaits;

{ drag-lint 2.15 -- lane THREADEND315: does a stretch of source wait for a thread? Asked by DRagLint.V315.ThreadEnds for the variable
  that holds the thread, and for the counter or event by which a thread says that it is done. Names only, no types: a name that is
  handed on counts as "somebody else may wait". }

interface

uses
  TreeSitter
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  ;

type
  /// <summary>How far a stretch of source waits for a thread, weakest first.</summary>
  /// <remarks>twLimited: it waits with a time limit and goes on when the time is over.</remarks>
  TThreadWait = (twNone, twLimited, twFull);

  /// <summary>A Boolean by which a thread says at its very end that it is done.</summary>
  TDoneFlag = record
    /// <summary>Lower-case name of the variable or field.</summary>
    Name: string;
    /// <summary>The value it has when the thread is done.</summary>
    Value: Boolean;
  end;

  /// <summary>The calls, dots, assignments and routines of one unit, and what they do with a thread.</summary>
  /// <remarks>Reads the unit once in Create. The unit must live longer. Not thread-safe.</remarks>
  TThreadWaits = class
  strict private
    FUnit: TV210Unit;
    FCalls: TArray<TTSNode>;
    FDots: TArray<TTSNode>;
    FAssigns: TArray<TTSNode>;
    FRoutines: TArray<TTSNode>;
    function FlagWait(const pLoop: TTSNode; const pFlag: TDoneFlag; pNeedsDot: Boolean): TThreadWait;
    function NamesRead(const pName: string): TArray<string>;
    function LastRoutineOf(const pBody: TTSNode): TTSNode;
    function DeniesClose(const pAssign: TTSNode; const pFlag: TDoneFlag): Boolean;
    function LimitOf(const pArguments: TArray<TTSNode>; pIndex: Integer): TThreadWait;
    function CallWait(const pCall: TTSNode; const pName: string): TThreadWait;
    function DotWait(const pDot: TTSNode; const pName: string): TThreadWait;
    function WithWaits(const pName: string; const pScope: TTSNode): TArray<TTSNode>;
    function Strongest(const pName: string; const pScope: TTSNode; pFreeWaits: Boolean; out pLine: Integer): TThreadWait;
    function LoopsUntilDone(const pWait: TTSNode): Boolean;
    function ResultOf(const pWait: TTSNode; out pMeansEnded: Boolean): string;
    function EndedWhen(const pCondition: TTSNode; const pLimited: TArray<TTSNode>; out pMeansEnded: Boolean): Boolean;
    function IsOnlyWhenEnded(const pWait: TTSNode; const pLimited: TArray<TTSNode>): Boolean;
    function HasReader(const pList: TTSNode): Boolean;
    function IsGiven(const pName: string; const pScope: TTSNode; pAsksLists: Boolean): Boolean;
    function RunBy(const pExecute: TTSNode; const pClass: string): TArray<TTSNode>;
  public
    /// <param name="pUnit">The parsed unit.</param>
    constructor Create(const pUnit: TV210Unit);
    /// <summary>True when a name occurs at or below a node as an identifier.</summary>
    /// <param name="pNode">Where to look; may be null.</param>
    /// <param name="pName">Lower-case name.</param>
    /// <returns>False for a null node.</returns>
    function Mentions(const pNode: TTSNode; const pName: string): Boolean;
    /// <summary>The last name of a target: FThread for Self.FThread, FThreads for FThreads[I].</summary>
    /// <param name="pNode">An expression.</param>
    /// <returns>Lower case; '' when it is no name.</returns>
    function NameOf(const pNode: TTSNode): string;
    /// <summary>The strongest wait for a name inside a node.</summary>
    /// <param name="pName">Lower-case name of a thread, a handle, a task, an event or a counter.</param>
    /// <param name="pScope">The routine or the whole unit.</param>
    /// <param name="pLine">Line of the last wait with a time limit, 0 = none.</param>
    /// <returns>twLimited also when a full wait stands where the code comes only after the thread has ended in time.</returns>
    function WaitFor(const pName: string; const pScope: TTSNode; out pLine: Integer): TThreadWait;
    /// <summary>True when the thread is handed on, so that code elsewhere may wait for it.</summary>
    /// <param name="pName">Lower-case name of the variable.</param>
    /// <param name="pScope">The routine or the whole unit.</param>
    /// <returns>True for an argument of a call that is not known to leave it alone, a copy into another variable, a result, a loop over it. For
    /// List := List + [Thread] the list must have a wait or be handed on itself.</returns>
    function IsHandedOn(const pName: string; const pScope: TTSNode): Boolean;
    /// <summary>True when somebody sets FreeOnTerminate of the object to True.</summary>
    /// <param name="pName">Lower-case name of the variable.</param>
    /// <param name="pScope">The routine or the whole unit.</param>
    /// <returns>True for the assignment itself; what the class does in its constructor is not looked at here.</returns>
    function IsSelfFreeing(const pName: string; const pScope: TTSNode): Boolean;
    /// <summary>The counters and events a stretch of thread code counts down or sets.</summary>
    /// <param name="pBody">The thread routine, or one method of the thread class.</param>
    /// <returns>Lower-case names; nil when the thread tells nobody.</returns>
    function Signals(const pBody: TTSNode): TArray<string>;
    /// <summary>True when anything in the unit waits for one of the names, with or without a limit.</summary>
    /// <param name="pNames">Names that Signals has given.</param>
    /// <param name="pLine">Line of a wait with a time limit when there is no better one; 0 otherwise.</param>
    /// <returns>twNone for no names.</returns>
    function WaitForSignals(const pNames: TArray<string>; out pLine: Integer): TThreadWait;
    /// <summary>The flags a stretch of thread code sets as its last act.</summary>
    /// <param name="pBody">The thread routine, or one method of the thread class.</param>
    /// <returns>nil when there is none; a property that reads such a field stands beside it. When the last act of the stretch is the call of a routine of
    /// this unit, the flags of that routine. A flag that is set before other work is none: whoever waits for it knows only that the thread has begun.</returns>
    function DoneFlags(const pBody: TTSNode): TArray<TDoneFlag>;
    /// <summary>How the unit waits in a loop for a flag: `while FBusy do Sleep(10)`, `repeat .. until FDone`.</summary>
    /// <param name="pFlags">Flags that DoneFlags has given, of this unit or of another one.</param>
    /// <param name="pBody">The code of the thread, whose own loops wait for nobody; may be null.</param>
    /// <param name="pNeedsDot">True: only X.Done counts, for a flag of a class of another unit.</param>
    /// <param name="pLine">Line of a loop that also ends without the flag, when there is no better one; 0 otherwise.</param>
    /// <returns>twLimited for a loop that something else can end: a second condition, Break, Exit.</returns>
    function WaitForFlags(const pFlags: TArray<TDoneFlag>; const pBody: TTSNode; pNeedsDot: Boolean; out pLine: Integer): TThreadWait;
    /// <summary>Does a form stay open while the thread runs: the starter sets a flag, and CanClose follows it?</summary>
    /// <param name="pStart">The place that starts the thread.</param>
    /// <param name="pRoutine">The routine it stands in; null = none.</param>
    /// <returns>False when the starter sets the flag again behind the start: it then says nothing about the thread.</returns>
    function HoldsFormOpen(const pStart, pRoutine: TTSNode): Boolean;
    /// <summary>Does the thread wait without a limit for another program that nothing in the unit ends?</summary>
    /// <param name="pExecute">The Execute of the thread class; may be null.</param>
    /// <param name="pClass">Lower-case name of the class.</param>
    /// <returns>True for WaitForSingleObject(X.hProcess, INFINITE) in Execute or in a routine of the unit that it runs. False when the unit has a
    /// TerminateProcess for that handle or keeps it in a variable: then other code may end the program.</returns>
    function WaitsForAProgram(const pExecute: TTSNode; const pClass: string): Boolean;
    /// <summary>The class a method belongs to.</summary>
    /// <param name="pRoutine">A defProc node; may be null.</param>
    /// <returns>Lower case; '' for a plain routine.</returns>
    function ClassOf(const pRoutine: TTSNode): string;
    /// <summary>The plain routine of this unit with a name.</summary>
    /// <param name="pName">Lower-case name.</param>
    /// <returns>A null node when the unit has none.</returns>
    function RoutineNamed(const pName: string): TTSNode;
    property Calls: TArray<TTSNode> read FCalls;
    property Dots: TArray<TTSNode> read FDots;
    property Assigns: TArray<TTSNode> read FAssigns;
    property Routines: TArray<TTSNode> read FRoutines;
  end;

/// <summary>True when one node lies inside another, or is it.</summary>
/// <param name="pInner">The node that may lie inside.</param>
/// <param name="pOuter">The node around it.</param>
/// <returns>False when either is null.</returns>
function LiesIn(const pInner, pOuter: TTSNode): Boolean;

/// <summary>The line of a node.</summary>
/// <param name="pNode">A node; not null.</param>
/// <returns>1-based.</returns>
function LineOf(const pNode: TTSNode): Integer;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , DRagLint.V311.CallFacts
  ;

const
  N_SUBSCRIPT = 'exprSubscript';
  N_IF = 'if';
  N_IF_ELSE = 'ifElse';
  N_WHILE = 'while';
  N_REPEAT = 'repeat';
  N_WITH = 'with';
  N_DO = 'kDo';
  N_FOREACH = 'foreach';
  N_ARGS = 'exprArgs';
  N_NOT = 'kNot';
  N_TRUE = 'kTrue';
  N_ADDRESS = 'kAt';
  F_THEN = 'then';
  F_ELSE = 'else';
  F_HEADER = 'header';
  F_NAME = 'name';
  F_OPERATOR = 'operator';
  N_BRACKETS = 'exprBrackets';
  RESULT_NAME = 'result';
  HANDLE_MEMBER = 'handle';
  PROCESS_MEMBER = 'hprocess'; { of TProcessInformation }
  FREE_ON_TERMINATE = 'freeonterminate';
  NO_LIMIT: array [0..3] of string = ('infinite', '$ffffffff', 'cardinal(-1)', 'dword(-1)');
  { what may still come behind the flag: nothing in it touches the program }
  LAST_CALLS: array [0..5] of string = ('endthread', 'exitthread', 'couninitialize', 'oleuninitialize', 'setevent', 'pulseevent');
  LEAVES_LOOP: array [0..3] of string = ('break', 'exit', 'abort', 'raise');
  FINISHED_MEMBER = 'finished';
  CLOSE_ANSWER = 'canclose'; { the var parameter of OnCloseQuery }
  WAYS_OUT: array [0..3] of string = ('exit', 'abort', 'halt', 'raise');
  { members of a thread, a task or an event that wait; Value of a future waits too }
  WAIT_MEMBERS: array [0..3] of string = ('waitfor', 'wait', 'value', 'getvalue');
  FREE_MEMBERS: array [0..2] of string = ('free', 'destroy', 'disposeof'); { TThread.Destroy waits }
  { calls that use a thread and keep nothing of it }
  USERS: array [0..35] of string = ('closehandle', 'waitforsingleobject', 'waitforsingleobjectex', 'waitformultipleobjects', 'waitformultipleobjectsex',
    'msgwaitformultipleobjects', 'msgwaitformultipleobjectsex', 'waitforall', 'waitforany', 'setthreadpriority', 'getthreadpriority', 'setthreadpriorityboost',
    'resumethread', 'suspendthread', 'terminatethread', 'getexitcodethread', 'getthreadid', 'getthreadtimes', 'setthreadaffinitymask', 'setthreadidealprocessor',
    'setthreaddescription', 'cancelsynchronousio', 'assigned', 'freeandnil', 'win32check', 'inttostr', 'inttohex', 'format', 'writeln', 'ord', 'sizeof', 'length', 'high', 'low',
    'setlength', 'namethreadfordebugging');
  { what a thread calls to say that it is done: with the event or counter as argument, and as a member of it }
  SIGNAL_CALLS: array [0..6] of string = ('setevent', 'pulseevent', 'releasesemaphore', 'atomicdecrement', 'interlockeddecrement', 'decrement', 'dec');
  SIGNAL_MEMBERS: array [0..2] of string = ('setevent', 'signal', 'release');

type
  TWaitCall = record
    Name: string;
    Limit: Integer; { index of the argument with the time limit }
  end;

const
  WAIT_CALLS: array [0..7] of TWaitCall = (
    (Name: 'waitforsingleobject'; Limit: 1), (Name: 'waitforsingleobjectex'; Limit: 1), (Name: 'waitformultipleobjects'; Limit: 3),
    (Name: 'waitformultipleobjectsex'; Limit: 3), (Name: 'msgwaitformultipleobjects'; Limit: 3), (Name: 'msgwaitformultipleobjectsex'; Limit: 2),
    (Name: 'waitforall'; Limit: 1), (Name: 'waitforany'; Limit: 1));

function LiesIn(const pInner, pOuter: TTSNode): Boolean;
begin
  Result:= not pInner.IsNull and not pOuter.IsNull and (pInner.StartByte >= pOuter.StartByte) and (pInner.EndByte <= pOuter.EndByte);
end;

function LineOf(const pNode: TTSNode): Integer;
begin
  Result:= Integer(pNode.StartPoint.Row) + 1;
end;

{ TThreadWaits }

constructor TThreadWaits.Create(const pUnit: TV210Unit);
begin
  inherited Create;
  FUnit:= pUnit;
  FCalls:= NodesOf(pUnit.Root, V210_CALL);
  FDots:= NodesOf(pUnit.Root, V210_DOT);
  FAssigns:= NodesOf(pUnit.Root, V210_ASSIGN);
  FRoutines:= NodesOf(pUnit.Root, V210_ROUTINE);
end;

function TThreadWaits.Mentions(const pNode: TTSNode; const pName: string): Boolean;
begin
  for var Ident: TTSNode in NodesOf(pNode, V210_IDENT) do
    if FUnit.Low(Ident) = pName then Exit(True);
  Result:= False;
end;

function TThreadWaits.NameOf(const pNode: TTSNode): string;
begin
  var Node: TTSNode:= V210Unwrap(pNode);
  while not Node.IsNull and (Node.NodeType = N_SUBSCRIPT) do Node:= V210Unwrap(Node.ChildByField(V210_F_ENTITY));
  if Node.IsNull or (Node.NodeType = V210_CALL) then Exit('');
  Result:= FUnit.Low(V210Leaf(Node));
end;

function TThreadWaits.ClassOf(const pRoutine: TTSNode): string;
begin
  Result:= '';
  if pRoutine.IsNull then Exit;
  var Name: string:= FUnit.Low(pRoutine.ChildByField(F_HEADER).ChildByField(F_NAME));
  var Last: Integer:= Name.LastIndexOf('.');
  if Last < 0 then Exit;
  Name:= Name.Substring(0, Last);
  Name:= Name.Substring(Name.LastIndexOf('.') + 1);
  Result:= Name.Split(['<'])[0].Trim;
end;

function TThreadWaits.RoutineNamed(const pName: string): TTSNode;
begin
  for var Routine: TTSNode in FRoutines do
    if FUnit.Low(Routine.ChildByField(F_HEADER).ChildByField(F_NAME)) = pName then Exit(Routine);
  Result:= Default(TTSNode);
end;

{ ---- waits ---- }

function TThreadWaits.LimitOf(const pArguments: TArray<TTSNode>; pIndex: Integer): TThreadWait;
begin
  if pIndex > High(pArguments) then Exit(twFull); { the parameter that is left out means no limit }
  var Limit: string:= FUnit.Low(pArguments[pIndex]).Replace(' ', '');
  if Limit = '0' then Exit(twNone); { only asks }
  Limit:= Limit.Substring(Limit.LastIndexOf('.') + 1);
  Result:= if MatchStr(Limit, NO_LIMIT) then twFull else twLimited;
end;

function TThreadWaits.CallWait(const pCall: TTSNode; const pName: string): TThreadWait;
var
  Arguments: TArray<TTSNode>;

  function Named: Boolean;
  begin
    for var Argument: TTSNode in Arguments do
      if Mentions(Argument, pName) then Exit(True);
    Result:= False;
  end;

begin
  Result:= twNone;
  var Called: string:= FUnit.Low(V210Leaf(pCall));
  Arguments:= V210Args(pCall);
  for var Known: TWaitCall in WAIT_CALLS do
    if Called = Known.Name then
    begin
      if Named then Result:= LimitOf(Arguments, Known.Limit);
      Exit;
    end;
  if MatchStr(Called, ['terminatethread', 'freeandnil']) and Named then Exit(twFull);
  var Entity: TTSNode:= V210Unwrap(pCall.ChildByField(V210_F_ENTITY));
  if Entity.IsNull or (Entity.NodeType <> V210_DOT) or (NameOf(Entity.ChildByField(V210_F_LHS)) <> pName) then Exit;
  if MatchStr(Called, WAIT_MEMBERS) then Exit(LimitOf(Arguments, 0));
  if MatchStr(Called, FREE_MEMBERS) then Result:= twFull;
end;

{ X.WaitFor and X.Free without brackets }
function TThreadWaits.DotWait(const pDot: TTSNode; const pName: string): TThreadWait;
begin
  Result:= twNone;
  if pDot.Parent.IsNull or ((pDot.Parent.NodeType = V210_CALL) and V210Same(pDot.Parent.ChildByField(V210_F_ENTITY), pDot)) then Exit;
  if NameOf(pDot.ChildByField(V210_F_LHS)) <> pName then Exit;
  var Member: string:= FUnit.Low(pDot.ChildByField(V210_F_RHS));
  if MatchStr(Member, WAIT_MEMBERS) or MatchStr(Member, FREE_MEMBERS) then Result:= twFull;
end;

{ The variable the answer of a wait goes to, and what True in it means. '' = none. }
function TThreadWaits.ResultOf(const pWait: TTSNode; out pMeansEnded: Boolean): string;
begin
  Result:= '';
  pMeansEnded:= True;
  for var Assign: TTSNode in FAssigns do
  begin
    var Value: TTSNode:= Assign.ChildByField(V210_F_RHS);
    if not LiesIn(pWait, Value) then Continue;
    EndedWhen(Value, [pWait], pMeansEnded);
    Result:= NameOf(AssignedTo(Assign));
  end;
end;

{ True for a wait with a time limit that is repeated until the thread has ended. }
function TThreadWaits.LoopsUntilDone(const pWait: TTSNode): Boolean;
var
  MeansEnded: Boolean;
begin
  var Answer: string:= ResultOf(pWait, MeansEnded);
  var Up: TTSNode:= pWait.Parent;
  while not Up.IsNull and (Up.NodeType <> V210_ROUTINE) do
  begin
    if MatchStr(Up.NodeType, [N_WHILE, N_REPEAT]) then
    begin
      var Condition: TTSNode:= Up.ChildByField(V210_F_CONDITION);
      if LiesIn(pWait, Condition) or ((Answer <> '') and Mentions(Condition, Answer)) then Exit(True);
      if MatchStr(FUnit.Low(Condition), [if Up.NodeType = N_WHILE then 'true' else 'false']) then Exit(True);
    end;
    Up:= Up.Parent;
  end;
  Result:= False;
end;

{ Does a condition ask whether the thread has ended? pMeansEnded: what True means. }
function TThreadWaits.EndedWhen(const pCondition: TTSNode; const pLimited: TArray<TTSNode>; out pMeansEnded: Boolean): Boolean;
var
  AnswerMeansEnded: Boolean;
begin
  Result:= False;
  pMeansEnded:= True;
  for var Wait: TTSNode in pLimited do
  begin
    if LiesIn(Wait, pCondition) then Result:= True
    else
    begin
      var Answer: string:= if LiesIn(pCondition, Wait) then '' else ResultOf(Wait, AnswerMeansEnded);
      if (Answer = '') or not Mentions(pCondition, Answer) then Continue;
      Result:= True;
      pMeansEnded:= AnswerMeansEnded;
    end;
  end;
  if not Result then Exit;
  var Text: string:= FUnit.Low(pCondition);
  if Text.Contains('<>') then pMeansEnded:= not pMeansEnded;
  if Text.Contains('timeout') and (Text.Contains('wait_timeout') or Text.Contains('wrtimeout')) then pMeansEnded:= not pMeansEnded;
  for var Unary: TTSNode in NodesOf(pCondition, V210_UNARY) do
    if Unary.ChildByField(F_OPERATOR).NodeType = N_NOT then
    begin
      { "not Assigned(X) or .." does not turn the answer round }
      var Asked: TTSNode:= Unary;
      for var Wait: TTSNode in pLimited do
        if LiesIn(Wait, Asked) or not LiesIn(Wait, pCondition) then
        begin
          pMeansEnded:= not pMeansEnded;
          Break;
        end;
    end;
end;

{ True when a full wait is reached only after a wait with a time limit has said that the thread has ended. }
function TThreadWaits.IsOnlyWhenEnded(const pWait: TTSNode; const pLimited: TArray<TTSNode>): Boolean;
var
  MeansEnded: Boolean;

  function Leaves(const pBranch: TTSNode): Boolean;
  begin
    if pBranch.IsNull then Exit(False);
    for var Ident: TTSNode in NodesOf(pBranch, V210_IDENT) do
      if MatchStr(FUnit.Low(Ident), WAYS_OUT) then Exit(True);
    Result:= NodesOf(pBranch, 'raise') <> nil;
  end;

begin
  Result:= False;
  if pLimited = nil then Exit;
  var Routine: TTSNode:= OuterRoutine(pWait);
  for var Kind: string in TArray<string>.Create(N_IF, N_IF_ELSE) do
    for var Question: TTSNode in NodesOf(Routine, Kind) do
    begin
      if (Question.StartByte > pWait.StartByte) or not EndedWhen(Question.ChildByField(V210_F_CONDITION), pLimited, MeansEnded) then Continue;
      var WhenEnded: TTSNode:= Question.ChildByField(if MeansEnded then F_THEN else F_ELSE);
      var Otherwise: TTSNode:= Question.ChildByField(if MeansEnded then F_ELSE else F_THEN);
      if LiesIn(pWait, WhenEnded) then Exit(True);
      if (Question.EndByte <= pWait.StartByte) and Leaves(Otherwise) then Exit(True);
    end;
end;

{ The waits in "with FThread do", where Free and WaitFor stand without the name. }
function TThreadWaits.WithWaits(const pName: string; const pScope: TTSNode): TArray<TTSNode>;

  function IsOf(const pBlock: TTSNode): Boolean;
  begin
    for var Part: TTSNode in V210Children(pBlock) do
    begin
      if Part.NodeType = N_DO then Break;
      if NameOf(Part) = pName then Exit(True);
    end;
    Result:= False;
  end;

begin
  Result:= nil;
  for var Block: TTSNode in NodesOf(pScope, N_WITH) do
  begin
    if not IsOf(Block) then Continue;
    for var Ident: TTSNode in NodesOf(Block, V210_IDENT) do
      if (MatchStr(FUnit.Low(Ident), FREE_MEMBERS) or (FUnit.Low(Ident) = WAIT_MEMBERS[0])) and (Ident.Parent.NodeType <> V210_DOT) then Result:= Result + [Ident];
  end;
end;

function TThreadWaits.WaitFor(const pName: string; const pScope: TTSNode; out pLine: Integer): TThreadWait;
begin
  Result:= Strongest(pName, pScope, True, pLine);
end;

{ pFreeWaits: Free of a thread waits for it, Free of an event does not. }
function TThreadWaits.Strongest(const pName: string; const pScope: TTSNode; pFreeWaits: Boolean; out pLine: Integer): TThreadWait;
var
  Limited, Full: TArray<TTSNode>;

  procedure Take(const pNode: TTSNode; pWait: TThreadWait);
  begin
    if not pFreeWaits and MatchStr(FUnit.Low(V210Leaf(pNode)), ['free', 'destroy', 'disposeof', 'freeandnil', 'terminatethread']) then Exit;
    if (pWait = twLimited) and LoopsUntilDone(pNode) then pWait:= twFull;
    if pWait = twFull then Full:= Full + [pNode]
    else if pWait = twLimited then Limited:= Limited + [pNode];
  end;

begin
  pLine:= 0;
  Limited:= nil;
  Full:= nil;
  for var Call: TTSNode in FCalls do
    if LiesIn(Call, pScope) then Take(Call, CallWait(Call, pName));
  for var Dot: TTSNode in FDots do
    if LiesIn(Dot, pScope) then Take(Dot, DotWait(Dot, pName));
  if pFreeWaits then
  begin
    Full:= Full + WithWaits(pName, pScope);
    { while not FThread.Finished do Sleep(10) }
    var Finished: TDoneFlag;
    Finished.Name:= FINISHED_MEMBER;
    Finished.Value:= True;
    for var Kind: string in TArray<string>.Create(N_WHILE, N_REPEAT) do
      for var Loop: TTSNode in NodesOf(pScope, Kind) do
        if Mentions(Loop.ChildByField(V210_F_CONDITION), pName) then
          case FlagWait(Loop, Finished, True) of
            twFull: Full:= Full + [Loop];
            twLimited: Limited:= Limited + [Loop];
          end;
  end;
  if Limited <> nil then pLine:= LineOf(Limited[High(Limited)]);
  for var Wait: TTSNode in Full do
    if not IsOnlyWhenEnded(Wait, Limited) then Exit(twFull);
  Result:= if Limited <> nil then twLimited else twNone;
end;

{ ---- who else has the thread ---- }

function TThreadWaits.IsHandedOn(const pName: string; const pScope: TTSNode): Boolean;
begin
  Result:= IsGiven(pName, pScope, True);
end;

{ Does the unit wait for what is in a list, or hand the list on? }
function TThreadWaits.HasReader(const pList: TTSNode): Boolean;
var
  Line: Integer;
begin
  var Name: string:= NameOf(pList);
  var Routine: TTSNode:= OuterRoutine(pList);
  if (Name = '') or (Name = RESULT_NAME) or IsParameter(FUnit, Routine, Name) then Exit(True);
  var IsLocal: Boolean:= (pList.Parent.NodeType = VARIABLE_DEF) or (DeclaredType(FUnit, Name, pList) <> '');
  var Scope: TTSNode:= if IsLocal then Routine else FUnit.Root;
  Result:= (WaitFor(Name, Scope, Line) <> twNone) or IsGiven(Name, Scope, False);
end;

{ pAsksLists: ask HasReader about a list that the thread is added to; False for the list itself, a list of lists counts as handed on. }
function TThreadWaits.IsGiven(const pName: string; const pScope: TTSNode; pAsksLists: Boolean): Boolean;

  function Gives(const pIdent: TTSNode): Boolean;
  begin
    var Node: TTSNode:= pIdent;
    var Up: TTSNode:= Node.Parent;
    var IsAdded: Boolean:= False; { List + [X] }
    { from the name to the whole expression: brackets, an index, Self.X, X.Handle, a cast, @X }
    while not Up.IsNull do
    begin
      var IsRight: Boolean:= (Up.NodeType = V210_DOT) and V210Same(Up.ChildByField(V210_F_RHS), Node);
      var IsHandle: Boolean:= (Up.NodeType = V210_DOT) and (FUnit.Low(Up.ChildByField(V210_F_RHS)) = HANDLE_MEMBER);
      var IsIndexed: Boolean:= (Up.NodeType = N_SUBSCRIPT) and V210Same(Up.ChildByField(V210_F_ENTITY), Node);
      var IsAddress: Boolean:= (Up.NodeType = V210_UNARY) and (Up.ChildByField(F_OPERATOR).NodeType = N_ADDRESS);
      var IsSum: Boolean:= (Up.NodeType = V210_BINARY) and (IsAdded or (Node.NodeType = N_BRACKETS)) and (FUnit.Low(Up.ChildByField(F_OPERATOR)) = '+');
      var IsWrapped: Boolean:= IsSum or MatchStr(Up.NodeType, ['exprParens', 'exprAs', N_BRACKETS]);
      if not (IsRight or IsHandle or IsIndexed or IsAddress or IsWrapped) then Break;
      IsAdded:= IsAdded or IsSum;
      Node:= Up;
      Up:= Node.Parent;
    end;
    if Up.IsNull then Exit(False);
    if Up.NodeType = V210_ASSIGN then
      Exit(LiesIn(Node, Up.ChildByField(V210_F_RHS)) and (not IsAdded or not pAsksLists or HasReader(AssignedTo(Up))));
    if Up.NodeType = N_FOREACH then Exit(not LiesIn(Node, Up.ChildByField(V210_F_BODY)));
    if Up.NodeType <> N_ARGS then Exit(False);
    var Called: string:= FUnit.Low(V210Leaf(Up.Parent));
    Result:= (Up.Parent.NodeType = V210_CALL) and not MatchText(Called, USERS);
  end;

begin
  for var Ident: TTSNode in NodesOf(pScope, V210_IDENT) do
    if (FUnit.Low(Ident) = pName) and Gives(Ident) then Exit(True);
  Result:= False;
end;

function TThreadWaits.IsSelfFreeing(const pName: string; const pScope: TTSNode): Boolean;
begin
  for var Assign: TTSNode in FAssigns do
  begin
    if not LiesIn(Assign, pScope) or (Assign.ChildByField(V210_F_RHS).NodeType <> N_TRUE) then Continue;
    var Target: TTSNode:= Assign.ChildByField(V210_F_LHS);
    if Target.IsNull or (Target.NodeType <> V210_DOT) or (FUnit.Low(Target.ChildByField(V210_F_RHS)) <> FREE_ON_TERMINATE) then Continue;
    if NameOf(Target.ChildByField(V210_F_LHS)) = pName then Exit(True);
  end;
  Result:= False;
end;

{ ---- the thread waits itself ---- }

{ pExecute, and the methods of the class and plain routines of this unit that it calls, also through one another. }
function TThreadWaits.RunBy(const pExecute: TTSNode; const pClass: string): TArray<TTSNode>;

  function Holds(const pList: TArray<TTSNode>; const pRoutine: TTSNode): Boolean;
  begin
    for var Known: TTSNode in pList do
      if V210Same(Known, pRoutine) then Exit(True);
    Result:= False;
  end;

begin
  Result:= [pExecute];
  var I: Integer:= 0;
  while I < Length(Result) do
  begin
    for var Routine: TTSNode in FRoutines do
    begin
      var Name: string:= FUnit.Low(Routine.ChildByField(F_HEADER).ChildByField(F_NAME));
      if MatchStr(ClassOf(Routine), ['', pClass]) and not Holds(Result, Routine) and Mentions(Result[I], Name.Substring(Name.LastIndexOf('.') + 1)) then
        Result:= Result + [Routine];
    end;
    Inc(I);
  end;
end;

function TThreadWaits.WaitsForAProgram(const pExecute: TTSNode; const pClass: string): Boolean;

  { by a call that ends it, or by a variable that other code may use }
  function MayBeEnded(const pHandle: string): Boolean;
  begin
    for var Call: TTSNode in FCalls do
      if (FUnit.Low(V210Leaf(Call)) = 'terminateprocess') and (V210Args(Call) <> nil) and (FUnit.Low(V210Args(Call)[0]) = pHandle) then Exit(True);
    for var Assign: TTSNode in FAssigns do
      if FUnit.Low(Assign.ChildByField(V210_F_RHS)) = pHandle then Exit(True);
    Result:= False;
  end;

begin
  Result:= False;
  if pExecute.IsNull then Exit;
  var Bodies: TArray<TTSNode>:= RunBy(pExecute, pClass);
  for var Call: TTSNode in FCalls do
  begin
    var Arguments: TArray<TTSNode>:= V210Args(Call);
    if (FUnit.Low(V210Leaf(Call)) <> WAIT_CALLS[0].Name) or (Length(Arguments) <= WAIT_CALLS[0].Limit) or (NameOf(Arguments[0]) <> PROCESS_MEMBER) then Continue;
    if (LimitOf(Arguments, WAIT_CALLS[0].Limit) <> twFull) or MayBeEnded(FUnit.Low(Arguments[0])) then Continue;
    for var Body: TTSNode in Bodies do
      if LiesIn(Call, Body) then Exit(True);
  end;
end;

{ ---- the thread says that it is done ---- }

function TThreadWaits.Signals(const pBody: TTSNode): TArray<string>;

  procedure Add(const pTarget: TTSNode);
  begin
    var Name: string:= NameOf(pTarget);
    if (Name <> '') and not MatchStr(Name, Result) then Result:= Result + [Name];
  end;

begin
  Result:= nil;
  if pBody.IsNull then Exit;
  for var Call: TTSNode in FCalls do
  begin
    if not LiesIn(Call, pBody) then Continue;
    var Arguments: TArray<TTSNode>:= V210Args(Call);
    if (Arguments <> nil) and MatchStr(FUnit.Low(V210Leaf(Call)), SIGNAL_CALLS) then Add(Arguments[0]);
  end;
  for var Dot: TTSNode in FDots do
    if LiesIn(Dot, pBody) and MatchStr(FUnit.Low(Dot.ChildByField(V210_F_RHS)), SIGNAL_MEMBERS) then Add(Dot.ChildByField(V210_F_LHS));
end;

function TThreadWaits.WaitForSignals(const pNames: TArray<string>; out pLine: Integer): TThreadWait;
var
  Line: Integer;
begin
  Result:= twNone;
  pLine:= 0;
  for var Name: string in pNames do
  begin
    var Found: TThreadWait:= Strongest(Name, FUnit.Root, False, Line);
    for var Kind: string in TArray<string>.Create(N_WHILE, N_REPEAT) do
      for var Loop: TTSNode in NodesOf(FUnit.Root, Kind) do
        if Mentions(Loop.ChildByField(V210_F_CONDITION), Name) then Found:= twFull;
    if Found <= Result then Continue;
    Result:= Found;
    pLine:= Line;
  end;
end;

{ ---- a flag instead of a wait ---- }

function TThreadWaits.DoneFlags(const pBody: TTSNode): TArray<TDoneFlag>;

  function IsLast(const pAssign: TTSNode): Boolean;
  begin
    for var Call: TTSNode in FCalls do
      if LiesIn(Call, pBody) and (Call.StartByte > pAssign.EndByte) and not MatchStr(FUnit.Low(V210Leaf(Call)), LAST_CALLS) then Exit(False);
    { a call without brackets is a statement of its own }
    for var Statement: TTSNode in NodesOf(pBody, V210_STATEMENT) do
      if (Statement.StartByte > pAssign.EndByte) and (NodesOf(Statement, V210_CALL) = nil) and (NodesOf(Statement, V210_ASSIGN) = nil) and
        not MatchStr(NameOf(Statement.NamedChild(0)), LAST_CALLS) then Exit(False);
    { set in each round of a loop: the work goes on }
    var Up: TTSNode:= pAssign.Parent;
    while not Up.IsNull and LiesIn(Up, pBody) do
    begin
      if MatchStr(Up.NodeType, [N_WHILE, N_REPEAT, N_FOREACH, 'for']) then Exit(False);
      Up:= Up.Parent;
    end;
    Result:= True;
  end;

begin
  Result:= nil;
  if pBody.IsNull then Exit;
  for var Assign: TTSNode in FAssigns do
  begin
    if not LiesIn(Assign, pBody) then Continue;
    var Value: string:= FUnit.Low(Assign.ChildByField(V210_F_RHS));
    if not MatchStr(Value, ['true', 'false']) or not IsLast(Assign) then Continue;
    var Flag: TDoneFlag;
    Flag.Name:= NameOf(AssignedTo(Assign));
    Flag.Value:= Value = 'true';
    if MatchStr(Flag.Name, ['', RESULT_NAME, FREE_ON_TERMINATE]) then Continue;
    for var Name: string in NamesRead(Flag.Name) do
    begin
      Flag.Name:= Name;
      Result:= Result + [Flag];
    end;
  end;
  if Result <> nil then Exit;
  var Called: TTSNode:= LastRoutineOf(pBody);
  if not Called.IsNull and not LiesIn(pBody, Called) and LastRoutineOf(Called).IsNull then Result:= DoneFlags(Called);
end;

{ The routine of this unit that pBody calls as its last act, also as `if Converter <> nil then Converter.Run`; null when that is
  something else. X.Run is the only method Run of the unit: the type of X is not asked. }
function TThreadWaits.LastRoutineOf(const pBody: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  var Last: TTSNode:= Default(TTSNode);
  for var Statement: TTSNode in NodesOf(pBody, V210_STATEMENT) do
    if Last.IsNull or (Statement.StartByte > Last.StartByte) then Last:= Statement;
  if Last.IsNull then Exit;
  for var Assign: TTSNode in NodesOf(pBody, V210_ASSIGN) do
    if Assign.StartByte > Last.StartByte then Exit;
  var Up: TTSNode:= Last.Parent;
  while not Up.IsNull and LiesIn(Up, pBody) do
  begin
    { called again and again, only sometimes, or with something behind it }
    if MatchStr(Up.NodeType, [N_WHILE, N_REPEAT, N_FOREACH, 'for', N_IF_ELSE, 'case', 'try']) then Exit;
    Up:= Up.Parent;
  end;
  var Called: TTSNode:= Last.NamedChild(0);
  if Called.NodeType = V210_CALL then Called:= Called.ChildByField(V210_F_ENTITY);
  var Name: string:= FUnit.Low(Called);
  if Name.StartsWith('self.') then Name:= Name.Substring(Length('self.'));
  var Outer: TTSNode:= pBody;
  while not Outer.IsNull and (Outer.NodeType <> V210_ROUTINE) do Outer:= Outer.Parent;
  var Owner: string:= ClassOf(Outer);
  if Owner <> '' then Result:= RoutineNamed(Owner + '.' + Name);
  if Result.IsNull then Result:= RoutineNamed(Name);
  if not Result.IsNull or (Called.NodeType <> V210_DOT) then Exit;
  Name:= Name.Substring(Name.LastIndexOf('.'));
  for var Routine: TTSNode in FRoutines do
    if FUnit.Low(Routine.ChildByField(F_HEADER).ChildByField(F_NAME)).EndsWith(Name) then
    begin
      if not Result.IsNull then Exit(Default(TTSNode));
      Result:= Routine;
    end;
end;
{ ---- a form that stays open ---- }

{ CanClose := not FBusy; if FBusy then CanClose := False. pFlag.Value = the value while the thread runs. }
function TThreadWaits.DeniesClose(const pAssign: TTSNode; const pFlag: TDoneFlag): Boolean;

  function Says(const pNode: TTSNode; pValue: Boolean): Boolean;
  begin
    var Text: string:= FUnit.Low(V210Unwrap(pNode));
    Result:= Text = (if pValue then pFlag.Name else 'not ' + pFlag.Name);
  end;

begin
  Result:= False;
  if NameOf(AssignedTo(pAssign)) <> CLOSE_ANSWER then Exit;
  var Value: TTSNode:= pAssign.ChildByField(V210_F_RHS);
  if FUnit.Low(Value) <> 'false' then Exit(Says(Value, not pFlag.Value));
  var Up: TTSNode:= pAssign.Parent;
  while not Up.IsNull and (Up.NodeType <> V210_ROUTINE) do
  begin
    if MatchStr(Up.NodeType, [N_IF, N_IF_ELSE]) then
      Exit(LiesIn(pAssign, Up.ChildByField(F_THEN)) and Says(Up.ChildByField(V210_F_CONDITION), pFlag.Value));
    Up:= Up.Parent;
  end;
end;

function TThreadWaits.HoldsFormOpen(const pStart, pRoutine: TTSNode): Boolean;

  { set again by the starter itself, not by the code of the thread }
  function IsSetAgain(const pName: string): Boolean;
  begin
    Result:= False;
    for var Assign: TTSNode in FAssigns do
      if LiesIn(Assign, pRoutine) and (Assign.StartByte > pStart.EndByte) and (NameOf(AssignedTo(Assign)) = pName) then Exit(True);
  end;

begin
  Result:= False;
  if pRoutine.IsNull then Exit;
  for var Assign: TTSNode in FAssigns do
  begin
    if not LiesIn(Assign, pRoutine) or (Assign.EndByte > pStart.StartByte) then Continue;
    var Value: string:= FUnit.Low(Assign.ChildByField(V210_F_RHS));
    if not MatchStr(Value, ['true', 'false']) then Continue;
    var Flag: TDoneFlag;
    Flag.Name:= NameOf(AssignedTo(Assign));
    Flag.Value:= Value = 'true';
    if (Flag.Name = '') or IsSetAgain(Flag.Name) then Continue;
    for var Answer: TTSNode in FAssigns do
      if DeniesClose(Answer, Flag) then Exit(True);
  end;
end;

{ The name itself and the properties that read it. }
function TThreadWaits.NamesRead(const pName: string): TArray<string>;
begin
  Result:= [pName];
  for var Prop: TTSNode in NodesOf(FUnit.Root, 'declProp') do
  begin
    var Getter: TTSNode:= Prop.ChildByField('getter');
    if not Getter.IsNull and (FUnit.Low(Getter) = pName) then Result:= Result + [FUnit.Low(Prop.ChildByField(F_NAME))];
  end;
end;

{ Does this loop go on until the flag has its last value? }
function TThreadWaits.FlagWait(const pLoop: TTSNode; const pFlag: TDoneFlag; pNeedsDot: Boolean): TThreadWait;
begin
  var Condition: TTSNode:= V210Unwrap(pLoop.ChildByField(V210_F_CONDITION));
  var Asked: TTSNode:= Default(TTSNode);
  for var Ident: TTSNode in NodesOf(Condition, V210_IDENT) do
    if (FUnit.Low(Ident) = pFlag.Name) and (not pNeedsDot or (Ident.Parent.NodeType = V210_DOT)) then Asked:= Ident;
  if Asked.IsNull then Exit(twNone);
  { what the flag is when the whole condition is True: turned round by "not" and by a comparison with False }
  var IsWhile: Boolean:= pLoop.NodeType = N_WHILE;
  var WhenTrue: Boolean:= True;
  var IsLimited: Boolean:= False;
  var Up: TTSNode:= Asked;
  while not Up.IsNull and LiesIn(Up, Condition) do
  begin
    if (Up.NodeType = V210_UNARY) and (Up.ChildByField(F_OPERATOR).NodeType = N_NOT) then WhenTrue:= not WhenTrue
    else if Up.NodeType = V210_BINARY then
    begin
      var Text: string:= FUnit.Low(Up);
      var Sign: string:= FUnit.Low(Up.ChildByField(F_OPERATOR));
      if (Sign = '=') or (Sign = '<>') then
      begin
        if Text.Contains('false') then WhenTrue:= not WhenTrue;
        if Sign = '<>' then WhenTrue:= not WhenTrue;
      end
      else if (Sign = 'and') = IsWhile then IsLimited:= True; { while FBusy and InTime do; until FDone or Late }
    end;
    Up:= Up.Parent;
  end;
  { a while loop ends when its condition is False, a repeat loop when it is True }
  var AtEnd: Boolean:= if IsWhile then not WhenTrue else WhenTrue;
  if AtEnd <> pFlag.Value then Exit(twNone);
  for var Ident: TTSNode in NodesOf(pLoop, V210_IDENT) do IsLimited:= IsLimited or MatchStr(FUnit.Low(Ident), LEAVES_LOOP);
  Result:= if IsLimited then twLimited else twFull;
end;

function TThreadWaits.WaitForFlags(const pFlags: TArray<TDoneFlag>; const pBody: TTSNode; pNeedsDot: Boolean; out pLine: Integer): TThreadWait;
begin
  Result:= twNone;
  pLine:= 0;
  for var Flag: TDoneFlag in pFlags do
    for var Kind: string in TArray<string>.Create(N_WHILE, N_REPEAT) do
      for var Loop: TTSNode in NodesOf(FUnit.Root, Kind) do
      begin
        if LiesIn(Loop, pBody) then Continue;
        var Found: TThreadWait:= FlagWait(Loop, Flag, pNeedsDot);
        if Found <= Result then Continue;
        Result:= Found;
        pLine:= if Found = twLimited then LineOf(Loop) else 0;
      end;
end;

end.