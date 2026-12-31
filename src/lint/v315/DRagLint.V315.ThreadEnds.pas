unit DRagLint.V315.ThreadEnds;

{ drag-lint 2.15 -- lane THREADEND315: threads that nobody waits for before the program ends. One analysis with two users: the rule
  thread-not-waited-for (DRagLint.V315.ThreadRules) and the marks of `run-order end` (DRagLint.Report.RunOrder.Threads).

  Why it matters, measured in the crash search of 2.14: a thread that takes its first step after the RTL has given its memory back
  ends the program with an access violation in System.ThreadWrapper; one that is still at work uses what the finalizations have freed. }

interface

uses
  System.Generics.Collections
  , TreeSitter
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  , DRagLint.V315.ThreadWaits
  ;

type
  /// <summary>Why nobody waits for a thread.</summary>
  TThreadGap = (
    /// <summary>The handle or object is not kept, or closed at once.</summary>
    tgNotKept,
    /// <summary>It is kept, and nothing waits for it.</summary>
    tgNoWait,
    /// <summary>The wait has a time limit, and the thread is let go when it is over.</summary>
    tgTimeLimit,
    /// <summary>The object frees itself (FreeOnTerminate), and nothing counts it.</summary>
    tgFreesItself,
    /// <summary>TThread.CreateAnonymousThread: frees itself too.</summary>
    tgAnonymous,
    /// <summary>A task of the thread pool without a Wait.</summary>
    tgTask,
    /// <summary>The wait for it has no limit, and the thread waits without a limit for another program.</summary>
    tgOutside);

  /// <summary>One start of a thread that nobody waits for.</summary>
  TLooseThread = record
    Gap: TThreadGap;
    /// <summary>What starts it, as written: BeginThread, TPump.Create, TTask.Run.</summary>
    Starter: string;
    /// <summary>The variable that has it, as written; '' = none.</summary>
    Kept: string;
    /// <summary>The thread class; '' for a thread without one.</summary>
    ThreadClass: string;
    /// <summary>The call that starts it.</summary>
    Place: TTSNode;
    /// <summary>1-based line of Place.</summary>
    Line: Integer;
    /// <summary>For tgTimeLimit the line of that wait; 0 when it stands in another unit.</summary>
    WaitLine: Integer;
  end;

  TThreadClasses = class;

  /// <summary>Looks for a class that no unit read so far declares, and hands its unit to Learn.</summary>
  /// <param name="pClass">Lower-case name.</param>
  /// <param name="pClasses">The collection to teach.</param>
  TThreadClassSource = reference to procedure(const pClass: string; const pClasses: TThreadClasses);

  /// <summary>The classes of the units read so far, and what their threads do at their end.</summary>
  /// <remarks>Keeps texts only, no nodes: a unit may be freed after Learn. Not thread-safe.</remarks>
  TThreadClasses = class
  strict private
  type
    TFacts = record
      Ancestor: string;
      FreesItself: Boolean;
      HandsItselfOut: Boolean;
      WaitsOutside: Boolean;
      Awaited: TThreadWait;
      Flags: TArray<TDoneFlag>;
    end;
  var
    FFacts: TDictionary<string, TFacts>;
    FAsked: TDictionary<string, Boolean>;
    FSource: TThreadClassSource;
    function Find(const pClass: string; out pFacts: TFacts): Boolean;
    procedure LearnMethods(const pUnit: TV210Unit; const pWaits: TThreadWaits; const pClass: string; var pFacts: TFacts);
  public
    /// <param name="pSource">Asked for an unknown class; nil = only what Learn was given.</param>
    constructor Create(const pSource: TThreadClassSource = nil);
    destructor Destroy; override;
    /// <summary>Reads the classes of a unit.</summary>
    /// <param name="pUnit">The parsed unit.</param>
    procedure Learn(const pUnit: TV210Unit);
    /// <summary>The thread classes among those read so far.</summary>
    /// <returns>Lower-case names, without TThread.</returns>
    function ThreadNames: TArray<string>;
    /// <param name="pClass">Lower-case name, without unit.</param>
    /// <returns>True for TThread and every class that descends from it, as far as the units are known.</returns>
    function IsThread(const pClass: string): Boolean;
    /// <param name="pClass">Lower-case name of a thread class.</param>
    /// <returns>True when a method of the class or of an ancestor sets FreeOnTerminate to True.</returns>
    function FreesItself(const pClass: string): Boolean;
    /// <param name="pClass">Lower-case name of a thread class.</param>
    /// <returns>True when the object gives itself to somebody, a list for example: whoever has it may wait.</returns>
    function HandsItselfOut(const pClass: string): Boolean;
    /// <param name="pClass">Lower-case name of a thread class.</param>
    /// <returns>True when its Execute, or that of an ancestor, waits without a limit for another program that its unit cannot end.</returns>
    function WaitsOutside(const pClass: string): Boolean;
    /// <param name="pClass">Lower-case name of a thread class.</param>
    /// <returns>How far the unit of the class waits for the counter or event that the thread changes at its end.</returns>
    function Awaited(const pClass: string): TThreadWait;
    /// <param name="pClass">Lower-case name of a thread class.</param>
    /// <returns>The flags its Execute, or that of an ancestor, sets as the last act.</returns>
    function FlagsOf(const pClass: string): TArray<TDoneFlag>;
  end;

/// <summary>The threads a unit starts and nobody waits for.</summary>
/// <param name="pUnit">The parsed unit.</param>
/// <param name="pClasses">The thread classes; the unit itself must have been given to Learn.</param>
/// <returns>In source order. Silent whenever the thread is handed on: somebody else may wait for it.</returns>
function LooseThreads(const pUnit: TV210Unit; const pClasses: TThreadClasses): TArray<TLooseThread>;

/// <summary>What is missing, as a sentence without a full stop.</summary>
/// <param name="pThread">The thread.</param>
/// <returns>For example 'nobody waits for it: the handle is not kept'.</returns>
function GapText(const pThread: TLooseThread): string;

/// <summary>How to repair it, as a sentence without a full stop.</summary>
/// <param name="pThread">The thread.</param>
/// <returns>The advice for its kind.</returns>
function RepairText(const pThread: TLooseThread): string;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Defaults
  , DRagLint.V311.CallFacts
  ;

const
  THREAD_CLASS = 'tthread';
  TASK_PREFIXES: array [0..1] of string = ('ttask.', 'system.threading.ttask.');
  TASK_STARTERS: array [0..2] of string = ('run', 'create', 'future');
  API_STARTERS: array [0..2] of string = ('beginthread', 'createthread', '_beginthreadex');
  API_ROUTINE_ARGUMENT = 2; { the thread routine, in all of API_STARTERS }
  ANONYMOUS = 'createanonymousthread';
  CREATE_PREFIX = 'create';
  START_MEMBERS: array [0..1] of string = ('start', 'resume');
  FREE_ON_TERMINATE = 'freeonterminate';
  MOST_ANCESTORS = 20;
  { calls that take Self and keep nothing of it }
  QUIET_WITH_SELF: array [0..6] of string = ('synchronize', 'queue', 'forcequeue', 'removequeuedevents', 'assigned', 'supports', 'namethreadfordebugging');

{ ---- texts ---- }

function GapText(const pThread: TLooseThread): string;
begin
  case pThread.Gap of
    tgNotKept: Result:= if pThread.ThreadClass = '' then 'nobody waits for it: its handle is not kept' else 'nobody waits for it: the object is not kept';
    tgNoWait: Result:= Format('nothing waits for %s', [pThread.Kept]);
    tgTimeLimit: Result:= if pThread.WaitLine = 0 then 'the wait for it has a time limit, and then it is let go'
      else Format('the wait for it in line %d has a time limit, and then it is let go', [pThread.WaitLine]);
    tgFreesItself: Result:= 'it frees itself (FreeOnTerminate), and nothing counts it or waits for it';
    tgAnonymous: Result:= 'an anonymous thread frees itself, and nothing counts it or waits for it';
    tgOutside: Result:= Format('the wait for %s has no time limit, and the thread itself waits for another program without one', [pThread.Kept]);
  else
    Result:= 'nothing waits for this task';
  end;
end;

function RepairText(const pThread: TLooseThread): string;
const
  COUNT_THEM = 'or count such threads and wait until the count is 0';
begin
  case pThread.Gap of
    tgNotKept: Result:= if pThread.ThreadClass = '' then 'Keep the handle, tell the thread to stop, and call WaitForSingleObject(Handle, INFINITE) before the program ends'
      else 'Keep the object and Free it before the program ends: Free waits';
    tgNoWait: Result:= if pThread.ThreadClass = '' then 'Tell the thread to stop and call WaitForSingleObject(Handle, INFINITE) before CloseHandle'
      else 'Free the object before the program ends: Free waits';
    tgTimeLimit: Result:= 'End what the thread is blocked in (CancelSynchronousIo, an event, a closed pipe), then wait without a limit';
    tgFreesItself: Result:= 'Leave FreeOnTerminate False, keep the object and Free it before the program ends, ' + COUNT_THEM;
    tgAnonymous: Result:= 'Keep the object, set FreeOnTerminate to False before Start and Free it before the program ends, ' + COUNT_THEM;
    tgOutside: Result:= 'Let the thread wait for the program and for an event that TerminatedSet sets (WaitForMultipleObjects)';
  else
    Result:= 'Keep the ITask and call Wait before the program ends';
  end;
end;

{ ---- TThreadClasses ---- }

constructor TThreadClasses.Create(const pSource: TThreadClassSource);
begin
  inherited Create;
  FSource:= pSource;
  FFacts:= TDictionary<string, TFacts>.Create;
  FAsked:= TDictionary<string, Boolean>.Create;
end;

destructor TThreadClasses.Destroy;
begin
  FAsked.Free;
  FFacts.Free;
  inherited Destroy;
end;

procedure TThreadClasses.LearnMethods(const pUnit: TV210Unit; const pWaits: TThreadWaits; const pClass: string; var pFacts: TFacts);
var
  Signals: TArray<string>;
  Line: Integer;

  function IsSelfGiven(const pIdent, pMethod: TTSNode): Boolean;
  begin
    if (pUnit.Low(pIdent) <> 'self') or not LiesIn(pIdent, pMethod) then Exit(False);
    var Up: TTSNode:= pIdent.Parent;
    if Up.NodeType = V210_ASSIGN then Exit(V210Same(Up.ChildByField(V210_F_RHS), pIdent));
    if Up.Parent.IsNull or (Up.Parent.NodeType <> V210_CALL) or not LiesIn(pIdent, Up.Parent.ChildByField('args')) then Exit(False);
    Result:= not MatchStr(pUnit.Low(V210Leaf(Up.Parent)), QUIET_WITH_SELF);
  end;

begin
  Signals:= nil;
  var Execute: TTSNode:= Default(TTSNode);
  for var Method: TTSNode in pWaits.Routines do
  begin
    if pWaits.ClassOf(Method) <> pClass then Continue;
    if pUnit.Low(Method.ChildByField('header').ChildByField('name')).EndsWith('.execute') then Execute:= Method;
    for var Assign: TTSNode in pWaits.Assigns do
      if LiesIn(Assign, Method) and (pUnit.Low(Assign.ChildByField(V210_F_RHS)) = 'true') and
        MatchStr(pUnit.Low(Assign.ChildByField(V210_F_LHS)), [FREE_ON_TERMINATE, 'self.' + FREE_ON_TERMINATE]) then pFacts.FreesItself:= True;
    for var Ident: TTSNode in NodesOf(Method, V210_IDENT) do
      pFacts.HandsItselfOut:= pFacts.HandsItselfOut or IsSelfGiven(Ident, Method);
    Signals:= Signals + pWaits.Signals(Method);
  end;
  pFacts.Awaited:= pWaits.WaitForSignals(Signals, Line);
  pFacts.WaitsOutside:= pWaits.WaitsForAProgram(Execute, pClass);
  pFacts.Flags:= pWaits.DoneFlags(Execute);
  var ByFlag: TThreadWait:= pWaits.WaitForFlags(pFacts.Flags, Execute, False, Line);
  if ByFlag > pFacts.Awaited then pFacts.Awaited:= ByFlag;
end;

procedure TThreadClasses.Learn(const pUnit: TV210Unit);
var
  Facts: TFacts;
begin
  var Waits: TThreadWaits:= TThreadWaits.Create(pUnit);
  try
    for var Declaration: TTSNode in NodesOf(pUnit.Root, 'declClass') do
    begin
      { the ancestor comes first; a forward declaration has none }
      var Ancestor: string:= '';
      for var Part: TTSNode in V210Children(Declaration) do
        if Part.NodeType = 'typeref' then
        begin
          Ancestor:= pUnit.Low(Part).Split(['<'])[0];
          Break;
        end;
      var Owner: TTSNode:= Declaration.Parent;
      while not Owner.IsNull and (Owner.NodeType <> 'declType') do Owner:= Owner.Parent;
      if Owner.IsNull or (Ancestor = '') then Continue;
      var Name: string:= pUnit.Low(Owner.ChildByField('name')).Split(['<'])[0].Trim;
      if FFacts.ContainsKey(Name) then Continue;
      Facts:= Default(TFacts);
      Facts.Ancestor:= Ancestor.Substring(Ancestor.LastIndexOf('.') + 1).Trim;
      FFacts.Add(Name, Facts);
      if not IsThread(Name) then Continue;
      LearnMethods(pUnit, Waits, Name, Facts);
      FFacts[Name]:= Facts;
    end;
  finally
    Waits.Free;
  end;
end;

function TThreadClasses.Find(const pClass: string; out pFacts: TFacts): Boolean;
begin
  Result:= FFacts.TryGetValue(pClass, pFacts);
  if Result or not Assigned(FSource) or not FAsked.TryAdd(pClass, True) then Exit;
  FSource(pClass, Self);
  Result:= FFacts.TryGetValue(pClass, pFacts);
end;

function TThreadClasses.ThreadNames: TArray<string>;
begin
  Result:= nil;
  for var Name: string in FFacts.Keys.ToArray do
    if IsThread(Name) then Result:= Result + [Name];
end;

function TThreadClasses.IsThread(const pClass: string): Boolean;
var
  Facts: TFacts;
begin
  var Name: string:= pClass;
  for var I: Integer:= 0 to MOST_ANCESTORS do
  begin
    if Name = THREAD_CLASS then Exit(True);
    if (Name = '') or not Find(Name, Facts) then Exit(False);
    Name:= Facts.Ancestor;
  end;
  Result:= False;
end;

function TThreadClasses.FreesItself(const pClass: string): Boolean;
var
  Facts: TFacts;
begin
  var Name: string:= pClass;
  for var I: Integer:= 0 to MOST_ANCESTORS do
  begin
    if not Find(Name, Facts) then Break;
    if Facts.FreesItself then Exit(True);
    Name:= Facts.Ancestor;
  end;
  Result:= False;
end;

function TThreadClasses.HandsItselfOut(const pClass: string): Boolean;
var
  Facts: TFacts;
begin
  var Name: string:= pClass;
  for var I: Integer:= 0 to MOST_ANCESTORS do
  begin
    if not Find(Name, Facts) then Break;
    if Facts.HandsItselfOut then Exit(True);
    Name:= Facts.Ancestor;
  end;
  Result:= False;
end;

function TThreadClasses.WaitsOutside(const pClass: string): Boolean;
var
  Facts: TFacts;
begin
  var Name: string:= pClass;
  for var I: Integer:= 0 to MOST_ANCESTORS do
  begin
    if not Find(Name, Facts) then Break;
    if Facts.WaitsOutside then Exit(True);
    Name:= Facts.Ancestor;
  end;
  Result:= False;
end;

function TThreadClasses.Awaited(const pClass: string): TThreadWait;
var
  Facts: TFacts;
begin
  Result:= twNone;
  var Name: string:= pClass;
  for var I: Integer:= 0 to MOST_ANCESTORS do
  begin
    if not Find(Name, Facts) then Break;
    if Facts.Awaited > Result then Result:= Facts.Awaited;
    Name:= Facts.Ancestor;
  end;
end;

function TThreadClasses.FlagsOf(const pClass: string): TArray<TDoneFlag>;
var
  Facts: TFacts;
begin
  Result:= nil;
  var Name: string:= pClass;
  for var I: Integer:= 0 to MOST_ANCESTORS do
  begin
    if not Find(Name, Facts) then Break;
    if Facts.Flags <> nil then Exit(Facts.Flags);
    Name:= Facts.Ancestor;
  end;
end;

{ ---- the starts of one unit ---- }

type
  TStartKind = (skApi, skObject, skAnonymous, skTask);

  { What happens to the value of a start. }
  TStartUse = (suDropped, suKept, suWith, suElsewhere);

  { Reads one unit. }
  TLooseThreadScan = class
  strict private
    FUnit: TV210Unit;
    FClasses: TThreadClasses;
    FWaits: TThreadWaits;
    FFound: TList<TLooseThread>;
    function KindOf(const pStart: TTSNode; out pClass: string): Boolean;
    function StartKind(const pStart: TTSNode; out pKind: TStartKind; out pClass: string): Boolean;
    function UseOf(const pStart: TTSNode; out pTarget: TTSNode; out pIsStarted: Boolean): TStartUse;
    function ScopeOf(const pTarget, pStart: TTSNode): TTSNode;
    function BodyOf(pKind: TStartKind; const pStart: TTSNode): TTSNode;
    function AwaitedElsewhere(pKind: TStartKind; const pStart: TTSNode; const pClass: string; out pLine: Integer): TThreadWait;
    function FreesItselfInWith(const pStart: TTSNode): Boolean;
    function IsHeldByItsClass(const pStart: TTSNode; const pClass: string): Boolean;
    function HangsAtTheEnd(const pStart, pScope: TTSNode; const pName, pClass: string): Boolean;
    function TakeKept(const pStart, pTarget: TTSNode; pKind: TStartKind; pFreesItself: Boolean; var pThread: TLooseThread): Boolean;
    procedure Check(const pStart: TTSNode);
  public
    constructor Create(const pUnit: TV210Unit; const pClasses: TThreadClasses);
    destructor Destroy; override;
    function Run: TArray<TLooseThread>;
  end;

constructor TLooseThreadScan.Create(const pUnit: TV210Unit; const pClasses: TThreadClasses);
begin
  inherited Create;
  FUnit:= pUnit;
  FClasses:= pClasses;
  FWaits:= TThreadWaits.Create(pUnit);
  FFound:= TList<TLooseThread>.Create;
end;

destructor TLooseThreadScan.Destroy;
begin
  FFound.Free;
  FWaits.Free;
  inherited Destroy;
end;

{ TFoo.Create, with or without arguments, of a thread class. }
function TLooseThreadScan.KindOf(const pStart: TTSNode; out pClass: string): Boolean;
begin
  pClass:= '';
  var Dot: TTSNode:= if pStart.NodeType = V210_CALL then V210Unwrap(pStart.ChildByField(V210_F_ENTITY)) else pStart;
  if Dot.IsNull or (Dot.NodeType <> V210_DOT) or not FUnit.Low(Dot.ChildByField(V210_F_RHS)).StartsWith(CREATE_PREFIX) then Exit(False);
  var Named: TTSNode:= V210Leaf(Dot.ChildByField(V210_F_LHS));
  if Named.IsNull then Exit(False);
  Result:= FClasses.IsThread(FUnit.Low(Named));
  if Result then pClass:= FUnit.Text(Named);
end;

function TLooseThreadScan.StartKind(const pStart: TTSNode; out pKind: TStartKind; out pClass: string): Boolean;
begin
  pClass:= '';
  pKind:= skObject;
  var Called: TTSNode:= if pStart.NodeType = V210_CALL then V210Unwrap(pStart.ChildByField(V210_F_ENTITY)) else pStart;
  if Called.IsNull then Exit(False);
  var Text: string:= FUnit.Low(Called).Replace(' ', '');
  if pStart.NodeType = V210_CALL then
  begin
    if MatchStr(SystemCallName(FUnit, pStart), API_STARTERS) then
    begin
      pKind:= skApi;
      Exit(True);
    end;
    if Text.EndsWith(THREAD_CLASS + '.' + ANONYMOUS) then
    begin
      pKind:= skAnonymous;
      Exit(True);
    end;
    for var Prefix: string in TASK_PREFIXES do
      if Text.StartsWith(Prefix) and MatchStr(Text.Substring(Prefix.Length).Split(['<'])[0], TASK_STARTERS) then
      begin
        pKind:= skTask;
        Exit(True);
      end;
  end;
  Result:= KindOf(pStart, pClass);
end;

{ From the start to the whole expression it stands in: brackets, a cast, .Start behind it. }
function TLooseThreadScan.UseOf(const pStart: TTSNode; out pTarget: TTSNode; out pIsStarted: Boolean): TStartUse;
begin
  pTarget:= Default(TTSNode);
  pIsStarted:= False;
  var Node: TTSNode:= pStart;
  var Up: TTSNode:= Node.Parent;
  while not Up.IsNull do
  begin
    var IsStart: Boolean:= (Up.NodeType = V210_DOT) and V210Same(V210Unwrap(Up.ChildByField(V210_F_LHS)), Node) and
      MatchStr(FUnit.Low(Up.ChildByField(V210_F_RHS)), START_MEMBERS);
    var IsCalled: Boolean:= (Up.NodeType = V210_CALL) and V210Same(Up.ChildByField(V210_F_ENTITY), Node);
    pIsStarted:= pIsStarted or IsStart;
    if not (IsStart or IsCalled or MatchStr(Up.NodeType, ['exprParens', 'exprAs'])) then Break;
    Node:= Up;
    Up:= Node.Parent;
  end;
  if Up.IsNull then Exit(suElsewhere);
  if Up.NodeType = V210_ASSIGN then
  begin
    pTarget:= AssignedTo(Up);
    Exit(suKept);
  end;
  if Up.NodeType = 'with' then Exit(suWith);
  { a comparison: "if BeginThread(..) = 0 then"; a statement: the value is dropped }
  if MatchStr(Up.NodeType, [V210_STATEMENT, V210_BINARY]) then Exit(suDropped);
  if (Up.NodeType = 'exprArgs') and (FUnit.Low(V210Leaf(Up.Parent)) = 'closehandle') then Exit(suDropped);
  Result:= suElsewhere;
end;

{ Where to look for the wait: the routine of a local variable, the whole unit for a field or a unit variable. }
function TLooseThreadScan.ScopeOf(const pTarget, pStart: TTSNode): TTSNode;
begin
  Result:= FUnit.Root;
  if FUnit.Low(pTarget).Contains('.') then Exit;
  var IsInline: Boolean:= not pTarget.Parent.IsNull and (pTarget.Parent.NodeType = VARIABLE_DEF);
  if IsInline or (DeclaredType(FUnit, FWaits.NameOf(pTarget), pStart) <> '') then Result:= OuterRoutine(pStart);
end;

{ The code the thread runs, when it stands in this unit. }
function TLooseThreadScan.BodyOf(pKind: TStartKind; const pStart: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  var Arguments: TArray<TTSNode>:= V210Args(pStart);
  var Index: Integer:= if pKind = skApi then API_ROUTINE_ARGUMENT else 0;
  if Index > High(Arguments) then Exit;
  Result:= Arguments[Index];
  if Result.NodeType = V210_LAMBDA then Exit;
  Result:= FWaits.RoutineNamed(FUnit.Low(Result).TrimLeft(['@']));
end;

{ Does somebody wait for what the thread says at its end? }
function TLooseThreadScan.AwaitedElsewhere(pKind: TStartKind; const pStart: TTSNode; const pClass: string; out pLine: Integer): TThreadWait;
begin
  pLine:= 0;
  var FlagLine: Integer;
  var ByFlag: TThreadWait;
  if pKind = skObject then
  begin
    Result:= FClasses.Awaited(LowerCase(pClass));
    ByFlag:= FWaits.WaitForFlags(FClasses.FlagsOf(LowerCase(pClass)), Default(TTSNode), True, FlagLine);
  end
  else
  begin
    var Body: TTSNode:= BodyOf(pKind, pStart);
    Result:= FWaits.WaitForSignals(FWaits.Signals(Body), pLine);
    ByFlag:= FWaits.WaitForFlags(FWaits.DoneFlags(Body), Body, False, FlagLine);
  end;
  if ByFlag <= Result then Exit;
  Result:= ByFlag;
  pLine:= FlagLine;
end;

function TLooseThreadScan.FreesItselfInWith(const pStart: TTSNode): Boolean;
begin
  var Block: TTSNode:= pStart.Parent;
  while Block.NodeType <> 'with' do Block:= Block.Parent;
  for var Assign: TTSNode in FWaits.Assigns do
    if LiesIn(Assign, Block) and (FUnit.Low(Assign.ChildByField(V210_F_LHS)) = FREE_ON_TERMINATE) and
      (FUnit.Low(Assign.ChildByField(V210_F_RHS)) = 'true') then Exit(True);
  Result:= False;
end;

{ In a method of the class itself (a constructor that calls another one), or the constructor hands the thread to somebody. }
function TLooseThreadScan.IsHeldByItsClass(const pStart: TTSNode; const pClass: string): Boolean;
begin
  Result:= (pClass <> '') and ((FWaits.ClassOf(OuterRoutine(pStart)) = pClass) or FClasses.HandsItselfOut(pClass));
end;

{ Does the full wait hold up the end of the program? One in the routine that starts the thread does not: its caller wants the result. }
function TLooseThreadScan.HangsAtTheEnd(const pStart, pScope: TTSNode; const pName, pClass: string): Boolean;
var
  Line: Integer;
begin
  Result:= (pClass <> '') and V210Same(pScope, FUnit.Root) and FClasses.WaitsOutside(LowerCase(pClass)) and
    (FWaits.WaitFor(pName, OuterRoutine(pStart), Line) <> twFull);
end;

{ The thread is kept in pTarget. False: something waits for it, or other code may. }
function TLooseThreadScan.TakeKept(const pStart, pTarget: TTSNode; pKind: TStartKind; pFreesItself: Boolean; var pThread: TLooseThread): Boolean;
const
  { with a variable and no wait }
  KEPT: array [TStartKind] of TThreadGap = (tgNoWait, tgNoWait, tgAnonymous, tgTask);
var
  Line: Integer;
begin
  var Name: string:= FWaits.NameOf(pTarget);
  var Scope: TTSNode:= ScopeOf(pTarget, pStart);
  if (Name = '') or (Name = 'result') or Scope.IsNull or IsParameter(FUnit, OuterRoutine(pStart), Name) or FWaits.IsHandedOn(Name, Scope) then Exit(False);
  var Wait: TThreadWait:= FWaits.WaitFor(Name, Scope, Line);
  pThread.Kept:= FUnit.Text(pTarget);
  pThread.Gap:= tgOutside;
  if Wait = twFull then Exit(HangsAtTheEnd(pStart, Scope, Name, pThread.ThreadClass));
  var FreesItself: Boolean:= pFreesItself or ((pKind = skObject) and FWaits.IsSelfFreeing(Name, Scope));
  pThread.WaitLine:= if Wait = twLimited then Line else 0;
  pThread.Gap:= if Wait = twLimited then tgTimeLimit else if FreesItself then tgFreesItself else KEPT[pKind];
  Result:= True;
end;

procedure TLooseThreadScan.Check(const pStart: TTSNode);
const
  { without a variable }
  DROPPED: array [TStartKind] of TThreadGap = (tgNotKept, tgNotKept, tgAnonymous, tgTask);
var
  Thread: TLooseThread;
  Kind: TStartKind;
  Target: TTSNode;
  IsStarted: Boolean;
  Line: Integer;
begin
  Thread:= Default(TLooseThread);
  if not StartKind(pStart, Kind, Thread.ThreadClass) then Exit;
  var Use: TStartUse:= UseOf(pStart, Target, IsStarted);
  { an object that is never started: another rule says so }
  var IsIdle: Boolean:= (Use = suDropped) and (Kind in [skAnonymous, skTask]) and not IsStarted and not FUnit.Low(pStart.ChildByField(V210_F_ENTITY)).Contains('.run');
  if (Use = suElsewhere) or IsIdle or IsHeldByItsClass(pStart, LowerCase(Thread.ThreadClass)) then Exit;
  var FreesItself: Boolean:= (Kind = skObject) and FClasses.FreesItself(LowerCase(Thread.ThreadClass));
  if Use = suWith then
  begin
    if not FreesItself and not ((Kind = skObject) and FreesItselfInWith(pStart)) then Exit;
    FreesItself:= True;
  end;
  Thread.Gap:= if FreesItself then tgFreesItself else DROPPED[Kind];
  if (Use = suKept) and not TakeKept(pStart, Target, Kind, FreesItself, Thread) then Exit;
  if FWaits.HoldsFormOpen(pStart, OuterRoutine(pStart)) then Exit;
  case AwaitedElsewhere(Kind, pStart, Thread.ThreadClass, Line) of
    twFull: Exit;
    twLimited:
      if not (Thread.Gap in [tgTimeLimit, tgOutside]) then
      begin
        Thread.Gap:= tgTimeLimit;
        Thread.WaitLine:= Line;
      end;
  end;
  Thread.Starter:= FUnit.Text(if pStart.NodeType = V210_CALL then pStart.ChildByField(V210_F_ENTITY) else pStart);
  Thread.Place:= pStart;
  Thread.Line:= LineOf(pStart);
  FFound.Add(Thread);
end;

function TLooseThreadScan.Run: TArray<TLooseThread>;
begin
  for var Call: TTSNode in FWaits.Calls do Check(Call);
  for var Dot: TTSNode in FWaits.Dots do
    if Dot.Parent.IsNull or (Dot.Parent.NodeType <> V210_CALL) or not V210Same(Dot.Parent.ChildByField(V210_F_ENTITY), Dot) then Check(Dot);
  FFound.Sort(TComparer<TLooseThread>.Construct(
    function(const pLeft, pRight: TLooseThread): Integer
    begin
      Result:= Integer(pLeft.Place.StartByte) - Integer(pRight.Place.StartByte);
    end));
  Result:= FFound.ToArray;
end;

function LooseThreads(const pUnit: TV210Unit; const pClasses: TThreadClasses): TArray<TLooseThread>;
begin
  var Scan: TLooseThreadScan:= TLooseThreadScan.Create(pUnit, pClasses);
  try
    Result:= Scan.Run;
  finally
    Scan.Free;
  end;
end;

end.
