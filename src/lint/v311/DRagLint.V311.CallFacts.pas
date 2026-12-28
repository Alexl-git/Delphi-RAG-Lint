unit DRagLint.V311.CallFacts;

{ Small questions the 2.11 rules about system calls ask of the syntax tree: is this the routine of Windows or the RTL, what did a
  variable get last before a place, and which routine is the outermost one. No rule of its own. }

interface

uses
  System.Generics.Collections
  , TreeSitter
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  ;

const
  /// <summary>Node type of an inline variable that gets its value where it is declared.</summary>
  VARIABLE_DEF = 'varAssignDef';

/// <summary>Lower-case name of the system routine a call or a bare name calls.</summary>
/// <param name="AUnit">The unit being linted.</param>
/// <param name="ANode">Any expression.</param>
/// <returns>'' for a method of an object, and for a routine of the project with the same name.</returns>
function SystemCallName(const AUnit: TV210Unit; const ANode: TTSNode): string;

/// <summary>The outermost routine around a node, so that a nested routine and its parent are seen as one.</summary>
/// <param name="ANode">Any node.</param>
/// <returns>The defProc node, or a null node at unit level.</returns>
function OuterRoutine(const ANode: TTSNode): TTSNode;

/// <summary>The node an assignment writes to; for an inline variable its name.</summary>
/// <param name="AAssign">An assignment node.</param>
/// <returns>The target.</returns>
function AssignedTo(const AAssign: TTSNode): TTSNode;

/// <summary>Every node of one type at or below ANode, in source order.</summary>
/// <param name="ANode">Where to start; a null node gives an empty result.</param>
/// <param name="AType">Node type wanted.</param>
/// <returns>The nodes.</returns>
function NodesOf(const ANode: TTSNode; const AType: string): TArray<TTSNode>;

/// <summary>True when a routine or one around it declares the name as a parameter.</summary>
/// <param name="AUnit">The unit being linted.</param>
/// <param name="ARoutine">The routine to ask; its nested routines are asked too.</param>
/// <param name="AName">The name, lower case.</param>
/// <returns>False for a null node.</returns>
function IsParameter(const AUnit: TV210Unit; const ARoutine: TTSNode; const AName: string): Boolean;

/// <summary>The declared type of a local variable or parameter, read from the source.</summary>
/// <param name="AUnit">The unit being linted; it needs no index.</param>
/// <param name="AName">The name.</param>
/// <param name="AAt">Where it is used; the innermost routine that declares it counts.</param>
/// <returns>Lower case without blanks; an empty text for a field, a name without a written type and an unknown name.</returns>
function DeclaredType(const AUnit: TV210Unit; const AName: string; const AAt: TTSNode): string;

/// <summary>The expression inside a cast to a handle or integer type, and without brackets.</summary>
/// <param name="AUnit">The unit being linted.</param>
/// <param name="ANode">Any expression; may be null.</param>
/// <returns>The node inside, or the node itself.</returns>
function WithoutCast(const AUnit: TV210Unit; const ANode: TTSNode): TTSNode;

/// <summary>The value a variable got last before a place in the same routine, as the source stands.</summary>
/// <param name="AUnit">The unit being linted.</param>
/// <param name="AVariable">The variable where it is read: a name or a dotted name.</param>
/// <param name="AFrom">Receives the end of that assignment; 0 when there is none.</param>
/// <returns>The right side of the assignment, casts removed; a null node when there is none.</returns>
function LastValue(const AUnit: TV210Unit; const AVariable: TTSNode; out AFrom: Cardinal): TTSNode;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , DRagLint.Core.Model
  ;

const
  PARAMETER = 'declArg';
  F_TYPE = 'type';
  DECLARATIONS: array[0..3] of string = ('declVar', PARAMETER, VARIABLE_DEF, 'varDef');
  { the units a system routine may be qualified with, and the units its symbol may stand in }
  SYSTEM_UNITS: array[0..7] of string = ('windows', 'winapi.windows', 'sysutils', 'system.sysutils', 'system', 'tlhelp32', 'winapi.tlhelp32', 'winapi');
  SYSTEM_PLACES: array[0..5] of string = ('winapi.', 'windows.', 'system.', 'sysutils.', 'tlhelp32.', 'classes.');
  HANDLE_CASTS: array[0..7] of string = ('thandle', 'integer', 'cardinal', 'longint', 'dword', 'nativeint', 'nativeuint', 'hwnd');

function SystemCallName(const AUnit: TV210Unit; const ANode: TTSNode): string;
var
  LSymbol: TSymbol;
begin
  Result:= '';
  var LNode: TTSNode:= V210Unwrap(ANode);
  if (not LNode.IsNull) and (LNode.NodeType = V210_CALL) then LNode:= LNode.ChildByField(V210_F_ENTITY);
  if LNode.IsNull then Exit;
  if (LNode.NodeType = V210_DOT) and not MatchStr(AUnit.Low(LNode.ChildByField(V210_F_LHS)), SYSTEM_UNITS) then Exit;
  var LName: TTSNode:= V210Leaf(LNode);
  if LName.IsNull then Exit;
  if AUnit.Target(LName, LSymbol) then
  begin
    var LIsSystem: Boolean:= False;
    for var LPlace: string in SYSTEM_PLACES do LIsSystem:= LIsSystem or StartsText(LPlace, LSymbol.QualifiedName);
    if not LIsSystem then Exit;
  end;
  Result:= AUnit.Low(LName);
end;

function OuterRoutine(const ANode: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  var LUp: TTSNode:= ANode.Parent;
  while not LUp.IsNull do
  begin
    if LUp.NodeType = V210_ROUTINE then Result:= LUp;
    LUp:= LUp.Parent;
  end;
end;

function AssignedTo(const AAssign: TTSNode): TTSNode;
begin
  Result:= AAssign.ChildByField(V210_F_LHS);
  if Result.IsNull then Result:= AAssign.NamedChild(0);
  if Result.IsNull or (Result.NodeType <> VARIABLE_DEF) then Exit;
  for var LChild: TTSNode in V210Children(Result) do
    if LChild.NodeType = V210_IDENT then Exit(LChild);
end;

function NodesOf(const ANode: TTSNode; const AType: string): TArray<TTSNode>;
begin
  var LNodes: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(ANode, AType, LNodes);
    Result:= LNodes.ToArray;
  finally
    LNodes.Free;
  end;
end;

function IsParameter(const AUnit: TV210Unit; const ARoutine: TTSNode; const AName: string): Boolean;
begin
  Result:= False;
  for var LDecl: TTSNode in NodesOf(ARoutine, PARAMETER) do
    for var LPart: TTSNode in V210Children(LDecl) do
      if AUnit.Name(LPart) = AName then Exit(True);
end;

// The node in ARoutine that declares AName; a null node when there is none.
function DeclarationIn(const AUnit: TV210Unit; const ARoutine: TTSNode; const AName: string): TTSNode;
begin
  for var LKind: string in DECLARATIONS do
    for var LDecl: TTSNode in NodesOf(ARoutine, LKind) do
      for var LPart: TTSNode in V210Children(LDecl) do
        if (LPart.NodeType = V210_IDENT) and SameText(AUnit.Text(LPart), AName) then Exit(LDecl);
  Result:= Default(TTSNode);
end;

function DeclaredType(const AUnit: TV210Unit; const AName: string; const AAt: TTSNode): string;
begin
  var LUp: TTSNode:= AAt.Parent;
  while not LUp.IsNull do
  begin
    if LUp.NodeType = V210_ROUTINE then
    begin
      var LDecl: TTSNode:= DeclarationIn(AUnit, LUp, AName);
      if not LDecl.IsNull then Exit(AUnit.Low(LDecl.ChildByField(F_TYPE)).Replace(' ', ''));
    end;
    LUp:= LUp.Parent;
  end;
  Result:= '';
end;

function WithoutCast(const AUnit: TV210Unit; const ANode: TTSNode): TTSNode;
begin
  Result:= V210Unwrap(ANode);
  while (not Result.IsNull) and (Result.NodeType = V210_CALL) and MatchStr(AUnit.Low(Result.ChildByField(V210_F_ENTITY)), HANDLE_CASTS) and
    (Length(V210Args(Result)) = 1) do Result:= V210Unwrap(V210Args(Result)[0]);
end;

function LastValue(const AUnit: TV210Unit; const AVariable: TTSNode; out AFrom: Cardinal): TTSNode;
begin
  Result:= Default(TTSNode);
  AFrom:= 0;
  var LName: string:= AUnit.Low(AVariable);
  for var LAssign: TTSNode in NodesOf(V210Routine(AVariable), V210_ASSIGN) do
    if (LAssign.EndByte <= AVariable.StartByte) and (AUnit.Low(AssignedTo(LAssign)) = LName) then
    begin
      AFrom:= LAssign.EndByte;
      Result:= WithoutCast(AUnit, LAssign.ChildByField(V210_F_RHS));
    end;
end;

end.
