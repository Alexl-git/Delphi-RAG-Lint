unit DRagLint.V311.FileAndRegistry;

{ Two rules about opening something for reading only and asking for more than that:
    file-read-locks-others -- fmOpenRead alone is the share mode 0: nobody else gets the file while it is open;
    registry-read-needs-admin -- TRegistry.Create without a parameter asks for KEY_ALL_ACCESS, which an ordinary user does not have
      in HKEY_LOCAL_MACHINE and HKEY_CLASSES_ROOT. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  ;

const
  /// <summary>Rule id: a file opened for reading without a share mode.</summary>
  RULE_READ_LOCKS_FILE = 'file-read-locks-others';
  /// <summary>Rule id: a machine-wide registry key opened for writing and only read.</summary>
  RULE_REGISTRY_READ = 'registry-read-needs-admin';

/// <summary>Reports TFileStream.Create(F, fmOpenRead), TBufferedFileStream.Create and FileOpen without a share mode.</summary>
/// <param name="AUnit">The unit being linted.</param>
/// <param name="AOut">Receives the findings.</param>
/// <remarks>Silent for a file the same routine wrote before under the same name, and in test code.</remarks>
procedure ScanReadLocksFile(const AUnit: TV210Unit; const AOut: TList<TLintFinding>);

/// <summary>Reports OpenKey(Key, False) of a local TRegistry that has write access and is only read.</summary>
/// <param name="AUnit">The unit being linted.</param>
/// <param name="AOut">Receives the findings.</param>
/// <remarks>Silent when the routine writes with the object, hands it on, or sets Access.</remarks>
procedure ScanRegistryRead(const AUnit: TV210Unit; const AOut: TList<TLintFinding>);

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Lint.QueryShapes
  , DRagLint.V311.CallFacts  // dl:unit DRagLint.V311.CallFacts accepted -- the node name belongs to the helper that reads such nodes
  ;

const
  M_CREATE = 'create';
  STREAMS: array[0..5] of string = ('tfilestream', 'classes.tfilestream', 'system.classes.tfilestream', 'tbufferedfilestream',
    'classes.tbufferedfilestream', 'system.classes.tbufferedfilestream');
  FILE_OPEN = 'fileopen';
  MODE_READ = 'fmopenread';
  MODE_CREATE = 'fmcreate';
  OPEN_ARGS = 2;
  WRITERS: array[0..7] of string = ('savetofile', 'writealltext', 'writeallbytes', 'writealllines', 'copyfile', 'copy', 'filecreate', 'assignfile');
  MSG_READ = '%s opens the file for this program alone: until it is closed every other program gets a sharing error, and this line fails when ' +
    'another program has the file open, even for reading. Add a share mode: fmOpenRead or fmShareDenyWrite, or fmShareDenyNone for a file that is still written';

  REGISTRY: array[0..2] of string = ('tregistry', 'registry.tregistry', 'system.win.registry.tregistry');
  WITH_NODE = 'with';
  P_ROOT = 'rootkey';
  P_ACCESS = 'access';
  M_OPEN = 'openkey';
  ROOT_ITSELF: array[0..1] of string = ('''''', '''\''');
  VALUE_FALSE = 'false';
  FREE_CALL = 'freeandnil';
  ROOTS: array[0..1] of string = ('hkey_local_machine', 'hkey_classes_root');
  WRITING: array[0..8] of string = ('write', 'delete', 'create', 'rename', 'move', 'load', 'restore', 'replace', 'unload');
  MSG_REGISTRY = 'OpenKey fails here for a user without administrator rights: TRegistry.Create without a parameter asks for write access to %s, and this ' +
    'routine only reads. Use OpenKeyReadOnly, or TRegistry.Create(KEY_READ)';

{ ---- file-read-locks-others ---- }

{ True when the routine wrote the file APath before the call AOpen: then it is a file of its own. }
function WroteItself(const AUnit: TV210Unit; const AOpen, APath: TTSNode): Boolean;
begin
  Result:= False;
  var LPath: string:= AUnit.Low(APath);
  for var LCall: TTSNode in NodesOf(OuterRoutine(AOpen), V210_CALL) do
  begin
    if LCall.StartByte >= AOpen.StartByte then Exit;
    var LName: string:= AUnit.Low(V210Leaf(LCall));
    var LWrites: Boolean:= MatchStr(LName, WRITERS) or ((LName = M_CREATE) and ContainsStr(AUnit.Low(LCall), MODE_CREATE));
    if not LWrites then Continue;
    for var LArg: TTSNode in V210Args(LCall) do
      if AUnit.Low(LArg) = LPath then Exit(True);
  end;
end;

procedure ScanReadLocksFile(const AUnit: TV210Unit; const AOut: TList<TLintFinding>);
begin
  { a test reads its own data }
  if IsTestCode(TAstParseCache.Get(AUnit.Ctx.Path).Src, AUnit.Ctx.Path) then Exit;
  for var LCall: TTSNode in NodesOf(AUnit.Root, V210_CALL) do
  begin
    var LArgs: TArray<TTSNode>:= V210Args(LCall);
    if (Length(LArgs) <> OPEN_ARGS) or (AUnit.Low(V210Unwrap(LArgs[1])) <> MODE_READ) then Continue;
    var LEntity: TTSNode:= LCall.ChildByField(V210_F_ENTITY);
    var LIsStream: Boolean:= (LEntity.NodeType = V210_DOT) and (AUnit.Low(LEntity.ChildByField(V210_F_RHS)) = M_CREATE) and
      MatchStr(AUnit.Low(LEntity.ChildByField(V210_F_LHS)), STREAMS);
    if not LIsStream and (SystemCallName(AUnit, LCall) <> FILE_OPEN) then Continue;
    if WroteItself(AUnit, LCall, LArgs[0]) then Continue;
    AOut.Add(AUnit.Finding(RULE_READ_LOCKS_FILE, V210_WARNING, Format(MSG_READ, [AUnit.Text(LEntity)]), LCall));
  end;
end;

{ ---- registry-read-needs-admin ---- }

type
  { One registry object made without a parameter, and the code that can use it. }
  TRegistryUse = record
    Variable: string;     // '' inside `with TRegistry.Create do`
    Code: TTSNode;
    FromByte: Cardinal;
  end;

{ TRegistry.Create, with or without empty brackets. }
function MakesRegistry(const AUnit: TV210Unit; const ANode: TTSNode): Boolean;
begin
  var LNode: TTSNode:= V210Unwrap(ANode);
  if (not LNode.IsNull) and (LNode.NodeType = V210_CALL) and (V210Args(LNode) = nil) then LNode:= LNode.ChildByField(V210_F_ENTITY);
  Result:= (not LNode.IsNull) and (LNode.NodeType = V210_DOT) and (AUnit.Low(LNode.ChildByField(V210_F_RHS)) = M_CREATE) and
    MatchStr(AUnit.Low(LNode.ChildByField(V210_F_LHS)), REGISTRY);
end;

{ The member of the registry object that ANode names, lower case; '' for every other expression. }
function MemberOf(const AUnit: TV210Unit; const AUse: TRegistryUse; const ANode: TTSNode): string;
begin
  Result:= '';
  var LNode: TTSNode:= V210Unwrap(ANode);
  if LNode.IsNull then Exit;
  if AUse.Variable = '' then Exit(AUnit.Name(LNode));
  if (LNode.NodeType = V210_DOT) and (AUnit.Name(LNode.ChildByField(V210_F_LHS)) = AUse.Variable) then
    Result:= AUnit.Low(LNode.ChildByField(V210_F_RHS));
end;

{ True when the code writes with the object, asks for other rights or gives the object away. }
function DoesMoreThanRead(const AUnit: TV210Unit; const AUse: TRegistryUse): Boolean;
begin
  Result:= True;
  for var LAssign: TTSNode in NodesOf(AUse.Code, V210_ASSIGN) do
  begin
    if MemberOf(AUnit, AUse, AssignedTo(LAssign)) = P_ACCESS then Exit;
    if (AUse.Variable <> '') and (AUnit.Name(LAssign.ChildByField(V210_F_RHS)) = AUse.Variable) then Exit;
  end;
  for var LCall: TTSNode in NodesOf(AUse.Code, V210_CALL) do
  begin
    var LMember: string:= MemberOf(AUnit, AUse, LCall.ChildByField(V210_F_ENTITY));
    var LArgs: TArray<TTSNode>:= V210Args(LCall);
    if (LMember = M_OPEN) and (Length(LArgs) = OPEN_ARGS) and (AUnit.Low(LArgs[1]) <> VALUE_FALSE) then Exit;
    for var LPrefix: string in WRITING do
      if LMember.StartsWith(LPrefix) then Exit;
    if (AUse.Variable = '') or (AUnit.Low(V210Leaf(LCall)) = FREE_CALL) then Continue;
    for var LArg: TTSNode in LArgs do
      if AUnit.Name(LArg) = AUse.Variable then Exit;
  end;
  Result:= False;
end;

{ The root key set last before APlace, as written; '' when the code sets none. }
function RootBefore(const AUnit: TV210Unit; const AUse: TRegistryUse; APlace: Cardinal): string;
begin
  Result:= '';
  for var LAssign: TTSNode in NodesOf(AUse.Code, V210_ASSIGN) do
    if (LAssign.StartByte >= AUse.FromByte) and (LAssign.StartByte < APlace) and (MemberOf(AUnit, AUse, AssignedTo(LAssign)) = P_ROOT) then
      Result:= AUnit.Text(V210Unwrap(LAssign.ChildByField(V210_F_RHS)));
end;

procedure CheckUse(const AUnit: TV210Unit; const AUse: TRegistryUse; const AOut: TList<TLintFinding>);
begin
  if AUse.Code.IsNull or DoesMoreThanRead(AUnit, AUse) then Exit;
  for var LCall: TTSNode in NodesOf(AUse.Code, V210_CALL) do
  begin
    if (LCall.StartByte < AUse.FromByte) or (MemberOf(AUnit, AUse, LCall.ChildByField(V210_F_ENTITY)) <> M_OPEN) then Continue;
    { the root key itself opens for everybody }
    var LArgs: TArray<TTSNode>:= V210Args(LCall);
    if (Length(LArgs) <> OPEN_ARGS) or MatchStr(AUnit.Text(LArgs[0]), ROOT_ITSELF) then Continue;
    var LRoot: string:= RootBefore(AUnit, AUse, LCall.StartByte);
    if MatchText(LRoot, ROOTS) then
      AOut.Add(AUnit.Finding(RULE_REGISTRY_READ, V210_WARNING, Format(MSG_REGISTRY, [LRoot]), LCall));
  end;
end;

procedure ScanRegistryRead(const AUnit: TV210Unit; const AOut: TList<TLintFinding>);
var
  LUse: TRegistryUse;
begin
  for var LAssign: TTSNode in NodesOf(AUnit.Root, V210_ASSIGN) do
  begin
    if not MakesRegistry(AUnit, LAssign.ChildByField(V210_F_RHS)) then Continue;
    LUse.Variable:= AUnit.Name(AssignedTo(LAssign));
    LUse.Code:= V210Routine(LAssign);
    LUse.FromByte:= LAssign.EndByte;
    var LTarget: TTSNode:= LAssign.ChildByField(V210_F_LHS);
    var LIsLocal: Boolean:= (DeclaredType(AUnit, LUse.Variable, LAssign) <> '') or (LTarget.NodeType = VARIABLE_DEF);
    if (LUse.Variable <> '') and LIsLocal then CheckUse(AUnit, LUse, AOut);
  end;
  for var LWith: TTSNode in NodesOf(AUnit.Root, WITH_NODE) do
  begin
    var LParts: TArray<TTSNode>:= V210Children(LWith);
    if (LParts = nil) or not MakesRegistry(AUnit, LParts[0]) then Continue;
    LUse.Variable:= '';
    LUse.Code:= LWith;
    LUse.FromByte:= LParts[0].EndByte;
    CheckUse(AUnit, LUse, AOut);
  end;
end;

end.
