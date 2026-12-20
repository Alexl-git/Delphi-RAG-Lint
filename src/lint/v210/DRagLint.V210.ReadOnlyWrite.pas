unit DRagLint.V210.ReadOnlyWrite;

{ A file stream opened with fmOpenRead, or a registry key opened for reading, and then written to: the write raises. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: a write to a file or a registry key that was opened for reading only.</summary>
  RULE_WRITE_TO_READ_ONLY = 'write-to-read-only-open';

/// <summary>Finds a write through a local TFileStream or TRegistry that was opened for reading only.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per write. Silent when the variable is assigned more than once, when the mode is not written out as
/// constants, and for a registry object that has any other open, changes Access or is handed to another routine.</returns>
function CheckReadOnlyWrite(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  , DRagLint.V151.CMP.Support
  ;

const
  N_IDENT = 'identifier';
  N_DOT = 'exprDot';
  N_CALL = 'exprCall';
  N_ASSIGN = 'assignment';
  N_INLINE_VAR = 'varAssignDef';
  F_ENTITY = 'entity';
  F_LHS = 'lhs';
  F_RHS = 'rhs';
  MODE_ARG = 1;
  MODE_READ = 'fmopenread';
  STREAM_WRITES: array[0..5] of string = ('write', 'writebuffer', 'writedata', 'writebufferdata', 'write64', 'copyfrom');
  REGISTRY_WRITES: array[0..13] of string = ('writestring', 'writeinteger', 'writebool', 'writefloat', 'writecurrency', 'writedate',
    'writetime', 'writedatetime', 'writeexpandstring', 'writemultistring', 'writebinarydata', 'writeint64', 'deletevalue', 'renamevalue');
  MSG_STREAM = '%s was opened with fmOpenRead on line %d, so this write fails. Open it with fmOpenReadWrite or fmOpenWrite';
  MSG_REGISTRY = '%s opened its key for reading on line %d, so this write fails. Use OpenKey with write access';

type
  { One local variable that holds a stream or a registry object. }
  TOpened = record
    Name  : string;
    Scope : TTSNode;
    Opened: TTSNode;
    IsKey : Boolean;
    function Holds(const ANode: TTSNode): Boolean;
    function Member(AUnit: TBugShapeUnit; const ATarget: TTSNode): string;
  end;

{ True for a node inside the routine of the variable. }
function TOpened.Holds(const ANode: TTSNode): Boolean;
begin
  Result:= (ANode.StartByte >= Scope.StartByte) and (ANode.EndByte <= Scope.EndByte);
end;

{ Name of the member ATarget reaches through the variable, lower case; '' for anything else. }
function TOpened.Member(AUnit: TBugShapeUnit; const ATarget: TTSNode): string;
begin
  Result:= '';
  if ATarget.IsNull or (ATarget.NodeType <> N_DOT) then Exit;
  if AUnit.Key(ATarget.ChildByField(F_LHS)) = Name then Result:= AUnit.Key(ATarget.ChildByField(F_RHS));
end;

{ True for `fmOpenRead`, alone or combined with share flags. AFound tells whether fmOpenRead itself was seen. }
function IsReadMode(AUnit: TBugShapeUnit; const AMode: TTSNode; var AFound: Boolean): Boolean;
begin
  if AMode.IsNull then Exit(False);
  if MatchStr(AMode.NodeType, [N_IDENT, N_DOT]) then
  begin
    var LName: string:= CmpLeaf(AUnit.Key(AMode));
    if LName = MODE_READ then AFound:= True;
    Exit((LName = MODE_READ) or StartsStr('fmshare', LName));
  end;
  Result:= MatchStr(AMode.NodeType, ['exprBinary', 'exprParens']);
  if not Result then Exit;
  for var I: Integer:= 0 to AMode.NamedChildCount - 1 do
    if not (MatchStr(AMode.NamedChild(I).NodeType, ['kOr', 'kAdd']) or IsReadMode(AUnit, AMode.NamedChild(I), AFound)) then
      Exit(False);
end;

{ Name of the variable an assignment sets, lower case; '' for a member. }
function AssignedName(AUnit: TBugShapeUnit; const AAssign: TTSNode): string;
begin
  var LTarget: TTSNode:= AAssign.NamedChild(0);
  if LTarget.NodeType = N_INLINE_VAR then LTarget:= TBugShapeUnit.ChildOfType(LTarget, N_IDENT);
  Result:= if LTarget.IsNull or (LTarget.NodeType <> N_IDENT) then '' else AUnit.Key(LTarget);
end;

function AssignedOnce(AUnit: TBugShapeUnit; const AOpened: TOpened): Boolean;
begin
  var LCount: Integer:= 0;
  for var LAssign: TTSNode in AUnit.Nodes(N_ASSIGN) do
    if AOpened.Holds(LAssign) and (AssignedName(AUnit, LAssign) = AOpened.Name) then Inc(LCount);
  Result:= LCount = 1;
end;

{ True when the variable itself is an argument of a call that is not FreeAndNil. }
function IsHandedOn(AUnit: TBugShapeUnit; const AOpened: TOpened; const ACall: TTSNode): Boolean;
begin
  Result:= False;
  for var I: Integer:= 0 to TBugShapeUnit.ArgCount(ACall) - 1 do
    if AUnit.Key(TBugShapeUnit.Arg(ACall, I)) = AOpened.Name then
      Exit(CmpLeaf(AUnit.Key(ACall.ChildByField(F_ENTITY))) <> 'freeandnil');
end;

{ True when every open of the registry object is for reading, whatever path leads to the write. Sets Opened to the first. }
function IsReadOnlyKey(AUnit: TBugShapeUnit; const ACreate: TTSNode; var AOpened: TOpened): Boolean;
begin
  for var LAssign: TTSNode in AUnit.Nodes(N_ASSIGN) do
    if AOpened.Holds(LAssign) and (AOpened.Member(AUnit, LAssign.NamedChild(0)) = 'access') then Exit(False);
  var LReadAccess: Boolean:= (ACreate.NodeType = N_CALL) and (TBugShapeUnit.ArgCount(ACreate) = 1)
    and (AUnit.Key(TBugShapeUnit.Arg(ACreate, 0)) = 'key_read');
  Result:= False;
  for var LCall: TTSNode in AUnit.Nodes(N_CALL) do
  begin
    if not AOpened.Holds(LCall) then Continue;
    if IsHandedOn(AUnit, AOpened, LCall) then Exit(False);
    var LMember: string:= AOpened.Member(AUnit, LCall.ChildByField(F_ENTITY));
    if not StartsStr('openkey', LMember) then Continue;
    if (LMember <> 'openkeyreadonly') and not LReadAccess then Exit(False);
    if not Result then AOpened.Opened:= LCall;
    Result:= True;
  end;
end;

{ True when AAssign creates a local stream or registry object that is open for reading only. }
function OpenedReadOnly(AUnit: TBugShapeUnit; const AAssign: TTSNode; out AOpened: TOpened): Boolean;
begin
  AOpened:= Default(TOpened);
  Result:= False;
  var LValue: TTSNode:= AAssign.NamedChild(AAssign.NamedChildCount - 1);
  var LEntity: TTSNode:= if LValue.NodeType = N_CALL then LValue.ChildByField(F_ENTITY) else LValue;
  if LEntity.IsNull or (LEntity.NodeType <> N_DOT) or (AUnit.Key(LEntity.ChildByField(F_RHS)) <> 'create') then Exit;
  var LClass: string:= CmpLeaf(AUnit.Key(LEntity.ChildByField(F_LHS)));
  if not MatchStr(LClass, ['tregistry', 'tfilestream']) then Exit;
  AOpened.IsKey:= LClass = 'tregistry';
  AOpened.Name:= AssignedName(AUnit, AAssign);
  AOpened.Scope:= TBugShapeUnit.OuterRoutine(AAssign);
  AOpened.Opened:= AAssign;
  if (AOpened.Name = '') or AOpened.Scope.IsNull then Exit;
  var LTarget: TTSNode:= AAssign.NamedChild(0);
  if not ((LTarget.NodeType = N_INLINE_VAR) or AUnit.IsLocalName(LTarget)) or not AssignedOnce(AUnit, AOpened) then Exit;
  if AOpened.IsKey then Exit(IsReadOnlyKey(AUnit, LValue, AOpened));
  var LFound: Boolean:= False;
  Result:= (LValue.NodeType = N_CALL) and IsReadMode(AUnit, TBugShapeUnit.Arg(LValue, MODE_ARG), LFound) and LFound;
end;

{ The writes through one opened variable. }
function WritesOf(AUnit: TBugShapeUnit; const AOpened: TOpened): TArray<TTSNode>;
begin
  Result:= nil;
  for var LCall: TTSNode in AUnit.Nodes(N_CALL) do
  begin
    if (LCall.StartByte < AOpened.Opened.StartByte) or not AOpened.Holds(LCall) then Continue;
    var LMember: string:= AOpened.Member(AUnit, LCall.ChildByField(F_ENTITY));
    if (AOpened.IsKey and MatchStr(LMember, REGISTRY_WRITES)) or (not AOpened.IsKey and MatchStr(LMember, STREAM_WRITES)) then
      Result:= Result + [LCall];
  end;
  if AOpened.IsKey then Exit;
  for var LAssign: TTSNode in AUnit.Nodes(N_ASSIGN) do
    if AOpened.Holds(LAssign) and (LAssign.StartByte > AOpened.Opened.StartByte)
      and (AOpened.Member(AUnit, LAssign.NamedChild(0)) = 'size') then Result:= Result + [LAssign];
end;

function CheckReadOnlyWrite(AUnit: TBugShapeUnit): TArray<TLintFinding>;
var
  LOpened: TOpened;
begin
  Result:= nil;
  for var LAssign: TTSNode in AUnit.Nodes(N_ASSIGN) do
  begin
    if not OpenedReadOnly(AUnit, LAssign, LOpened) then Continue;
    for var LWrite: TTSNode in WritesOf(AUnit, LOpened) do
      Result:= Result + [AUnit.Finding(RULE_WRITE_TO_READ_ONLY, LWrite,
        Format(if LOpened.IsKey then MSG_REGISTRY else MSG_STREAM, [LOpened.Name, TBugShapeUnit.LineOf(LOpened.Opened)]))];
  end;
end;

end.
