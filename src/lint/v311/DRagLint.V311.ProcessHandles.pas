unit DRagLint.V311.ProcessHandles;

{ process-handles-not-closed: CreateProcess fills hProcess and hThread of its last argument. Both are handles of this program, also when
  the started program has ended long ago. The usual slip is to wait for the process and to close one of them or none. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  ;

const
  /// <summary>Rule id: a handle from CreateProcess that nobody closes.</summary>
  RULE_PROCESS_HANDLES = 'process-handles-not-closed';

/// <summary>Reports CreateProcess calls whose process or thread handle is not closed.</summary>
/// <param name="AUnit">The unit being linted; without an index the type of the record is unknown and nothing is reported.</param>
/// <param name="AOut">Receives the findings, one per call.</param>
/// <remarks>Only a record in a local variable. Silent when a handle or the whole record is handed on.</remarks>
procedure ScanProcessHandles(const AUnit: TV210Unit; const AOut: TList<TLintFinding>);

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  , DRagLint.V311.CallFacts
  ;

const
  STARTERS: array[0..10] of string = ('createprocess', 'createprocessa', 'createprocessw', 'createprocessasuser', 'createprocessasusera',
    'createprocessasuserw', 'createprocesswithlogon', 'createprocesswithlogonw', 'createprocesswithtoken', 'createprocesswithtokenw',
    'createprocessinternalw');
  RECORDS: array[0..4] of string = ('tprocessinformation', 'process_information', '_process_information', 'windows.tprocessinformation',
    'winapi.windows.tprocessinformation');
  HANDLES: array[0..1] of string = ('hProcess', 'hThread');
  { calls that use a handle and leave it open; every other call may close it }
  USERS: array[0..19] of string = ('waitforsingleobject', 'waitforsingleobjectex', 'waitforinputidle', 'getexitcodeprocess', 'getexitcodethread',
    'terminateprocess', 'resumethread', 'suspendthread', 'msgwaitformultipleobjects', 'msgwaitformultipleobjectsex', 'setpriorityclass',
    'setthreadpriority', 'assignprocesstojobobject', 'getprocessid', 'getprocesstimes', 'openprocesstoken', 'readprocessmemory',
    'writeprocessmemory', 'getprocessmemoryinfo', 'waitformultipleobjects');
  { calls that take the whole record and keep nothing of it }
  FILLERS: array[0..3] of string = ('fillchar', 'zeromemory', 'sizeof', 'default');
  WITH_NODE = 'with';
  MSG = '%s: nobody closes %s of %s. Each call leaves %s open until this program ends. Call CloseHandle for hProcess and hThread when CreateProcess ' +
    'returned True';

{ True when AArg is the name AName itself or @AName. }
function IsWhole(const AUnit: TV210Unit; const AArg: TTSNode; const AName: string): Boolean;
begin
  Result:= MatchStr(AUnit.Low(V210Unwrap(AArg)), [AName, '@' + AName]);
end;

{ True when the routine gives the record itself to somebody. }
function IsHandedOn(const AUnit: TV210Unit; const ARoutine: TTSNode; const AName: string): Boolean;
begin
  Result:= True;
  for var LCall: TTSNode in NodesOf(ARoutine, V210_CALL) do
  begin
    var LCalled: string:= AUnit.Low(V210Leaf(LCall));
    if MatchStr(LCalled, STARTERS) or MatchStr(LCalled, FILLERS) then Continue;
    for var LArg: TTSNode in V210Args(LCall) do
      if IsWhole(AUnit, LArg, AName) then Exit;
  end;
  for var LAssign: TTSNode in NodesOf(ARoutine, V210_ASSIGN) do
    if IsWhole(AUnit, LAssign.ChildByField(V210_F_RHS), AName) then Exit;
  for var LWith: TTSNode in NodesOf(ARoutine, WITH_NODE) do
    for var LPart: TTSNode in V210Children(LWith) do
      if AUnit.Name(LPart) = AName then Exit;
  Result:= False;
end;

{ True when the handle AField leaves the record: it goes to a call that is not known to leave it open, or into another variable. }
function MayBeClosed(const AUnit: TV210Unit; const ARoutine: TTSNode; const AName, AField: string): Boolean;
begin
  Result:= False;
  for var LDot: TTSNode in NodesOf(ARoutine, V210_DOT) do
  begin
    if (AUnit.Name(LDot.ChildByField(V210_F_LHS)) <> AName) or not SameText(AUnit.Text(LDot.ChildByField(V210_F_RHS)), AField) then Continue;
    var LUp: TTSNode:= LDot.Parent;
    while (not LUp.IsNull) and not MatchStr(LUp.NodeType, [V210_CALL, V210_ASSIGN, V210_STATEMENT, V210_ROUTINE, V210_BINARY]) do LUp:= LUp.Parent;
    if LUp.IsNull then Continue;
    if (LUp.NodeType = V210_CALL) and not MatchStr(AUnit.Low(V210Leaf(LUp)), USERS) then Exit(True);
    if (LUp.NodeType = V210_ASSIGN) and (LDot.StartByte >= LUp.ChildByField(V210_F_RHS).StartByte) then Exit(True);
  end;
end;

procedure ScanProcessHandles(const AUnit: TV210Unit; const AOut: TList<TLintFinding>);
begin
  for var LCall: TTSNode in NodesOf(AUnit.Root, V210_CALL) do
  begin
    if not MatchStr(SystemCallName(AUnit, LCall), STARTERS) then Continue;
    var LArgs: TArray<TTSNode>:= V210Args(LCall);
    var LRoutine: TTSNode:= OuterRoutine(LCall);
    if (LArgs = nil) or LRoutine.IsNull then Continue;
    var LName: string:= AUnit.Name(LArgs[High(LArgs)]);
    if (LName = '') or not MatchStr(AUnit.LocalType(LName, LCall), RECORDS) or IsParameter(AUnit, LRoutine, LName) then Continue;
    if IsHandedOn(AUnit, LRoutine, LName) then Continue;
    var LOpen: TArray<string>:= nil;
    for var LHandle: string in HANDLES do
      if not MayBeClosed(AUnit, LRoutine, LName, LHandle) then LOpen:= LOpen + [LHandle];
    if LOpen = nil then Continue;
    AOut.Add(AUnit.Finding(RULE_PROCESS_HANDLES, V210_WARNING, Format(MSG, [AUnit.Text(V210Leaf(LCall)), string.Join(' and ', LOpen),
      AUnit.Text(LArgs[High(LArgs)]), if Length(LOpen) = 1 then 'one handle' else 'two handles']), LCall));
  end;
end;

end.
