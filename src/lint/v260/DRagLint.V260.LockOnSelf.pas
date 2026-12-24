unit DRagLint.V260.LockOnSelf;

{ `TMonitor.Enter(Self)` (or MonitorEnter / TryEnter) in a method of a class that other units can see: any code that holds
  a reference to the instance can take the same monitor, so the lock is shared with callers the class never meets and a
  deadlock needs no more than a caller that locks the object while it calls in. A private `FLock: TObject` created for the
  purpose cannot be reached from outside. A class declared in the implementation section (or in a program) cannot be
  reached from another unit and stays silent.

  A monitor on a string, a class reference, Application or Screen is lock-on-unsuitable-object (V210.LockRules) and is not
  repeated here; a lock on a global instance shared between units is not read by this rule. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: a monitor taken on Self in a class declared in the interface section.</summary>
  RULE_LOCK_ON_SHARED_OBJECT = 'lock-on-shared-object';

/// <summary>Finds `TMonitor.Enter(Self)`, `TMonitor.TryEnter(Self)`, `MonitorEnter(Self)` and `MonitorTryEnter(Self)` (also with
/// a `TObject(Self)` cast) inside a method of a class declared before the `implementation` keyword.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per call, on the call. Silent for a class in the implementation section, for a call outside a method of
/// a class, for any argument that is not Self, and for `TMonitor.Exit`.</returns>
/// <remarks>Default OFF: a class that documents itself as private to its unit and locks itself on purpose is reported too.
/// A call inside an anonymous method is attributed to the outermost method.</remarks>
function CheckLockOnShared(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  ;

const
  N_CALL = 'exprCall';
  N_CLASS = 'declClass';
  F_ENTITY = 'entity';
  KEY_SELF = 'self';
  KEY_SELF_CAST = 'tobject(self)';
  KW_IMPLEMENTATION = 'implementation';
  ENTER_CALLS: array[0..7] of string = ('tmonitor.enter', 'system.tmonitor.enter', 'tmonitor.tryenter',
    'system.tmonitor.tryenter', 'monitorenter', 'system.monitorenter', 'monitortryenter', 'system.monitortryenter');
  MSG_SELF = 'Monitor taken on Self of %s, a class other units can see: any caller that holds the instance can take the ' +
    'same lock and deadlock with this code. Lock a private object created for the purpose (FLock: TObject)';

{ Zero-based line of the `implementation` keyword that stands alone on a line; -1 when the file has none (a program). }
function ImplementationRow(const ASource: string): Integer;
begin
  var LLines: TArray<string>:= ASource.Split([#10]);
  for var I: Integer:= 0 to High(LLines) do
    if SameText(Trim(LLines[I]), KW_IMPLEMENTATION) then Exit(I);
  Result:= -1;
end;

{ The class a method header belongs to: `TFoo` of `procedure TFoo.Bar(..)`; '' for a routine that is not a method. }
function MethodClass(const ARoutineText: string): string;
begin
  Result:= '';
  var LHead: string:= ARoutineText;
  for var LStop: Char in [';', '(', ':'] do
  begin
    var LEnd: Integer:= Pos(LStop, LHead);
    if LEnd > 0 then LHead:= Copy(LHead, 1, LEnd - 1);
  end;
  LHead:= Trim(LHead);
  var LDot: Integer:= LastDelimiter('.', LHead);
  if LDot = 0 then Exit;
  var LName: string:= Copy(LHead, 1, LDot - 1);
  Result:= Trim(Copy(LName, LastDelimiter(' ', LName) + 1, MaxInt));
  { a nested class: TOuter.TInner.Bump belongs to TInner, the last segment outside any <..> }
  var LNested: Integer:= LastDelimiter('.', Result);
  if (LNested > 0) and (LNested > LastDelimiter('>', Result)) then Result:= Copy(Result, LNested + 1, MaxInt);
end;

function CheckLockOnShared(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  var LCalls: TArray<TTSNode>:= AUnit.Nodes(N_CALL);
  if Length(LCalls) = 0 then Exit;
  var LRoot: TTSNode:= LCalls[0];
  while not LRoot.Parent.IsNull do LRoot:= LRoot.Parent;
  var LImplRow: Integer:= ImplementationRow(AUnit.Text(LRoot));
  if LImplRow < 0 then Exit;
  var LPublic: TArray<string>:= nil;
  for var LClass: TTSNode in AUnit.Nodes(N_CLASS) do
    if Integer(LClass.StartPoint.Row) < LImplRow then LPublic:= LPublic + [AUnit.ClassKey(LClass)];
  if Length(LPublic) = 0 then Exit;
  for var LCall: TTSNode in LCalls do
  begin
    if not MatchStr(AUnit.Key(LCall.ChildByField(F_ENTITY)), ENTER_CALLS) then Continue;
    if TBugShapeUnit.ArgCount(LCall) <> 1 then Continue;
    var LArgKey: string:= AUnit.Key(TBugShapeUnit.Strip(TBugShapeUnit.Arg(LCall, 0)));
    if (LArgKey <> KEY_SELF) and (LArgKey <> KEY_SELF_CAST) then Continue;
    var LRoutine: TTSNode:= TBugShapeUnit.OuterRoutine(LCall);
    if LRoutine.IsNull then Continue;
    var LOwner: string:= MethodClass(AUnit.Text(LRoutine));
    if (LOwner = '') or not MatchText(LOwner, LPublic) then Continue;
    Result:= Result + [AUnit.Finding(RULE_LOCK_ON_SHARED_OBJECT, LCall, Format(MSG_SELF, [LOwner]))];
  end;
end;

end.
