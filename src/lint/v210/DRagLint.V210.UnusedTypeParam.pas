unit DRagLint.V210.UnusedTypeParam;

{ Rule unused-type-parameter. A generic type or method whose type parameter appears neither in its declaration nor in the
  bodies of its methods: every instance is the same code under another name. }

interface

uses
  DRagLint.V210.BugShape.Support
  , DRagLint.V210.Modern.Support // dl:unit DRagLint.V210.Modern.Support accepted -- the shared category / severity consts of this rule family are declared once there
  ;

const
  /// <summary>Rule id: a generic type parameter nothing uses.</summary>
  RULE_UNUSED_TYPE_PARAMETER = 'unused-type-parameter';

/// <summary>Finds type parameters of generic types and methods that are never named again.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One hit per parameter. Silent for an interface (containers and Supports use its parameter as a tag), a forward
/// declaration, a virtual or overriding method, and a type that holds a
/// compiler directive (an include file may use the parameter).</returns>
function CheckUnusedTypeParam(AUnit: TBugShapeUnit): TArray<TModernHit>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  ;

const
  N_TEMPLATE = 'genericTpl';
  F_NAME = 'name';
  MSG = 'Type parameter %s of %s is never used: every instance is the same code. Remove it, or use it';

{ The parameter names of a genericTpl node: the identifiers before the colon of every genericArg. }
function ParamNames(const ATemplate: TTSNode): TArray<TTSNode>;
begin
  Result:= nil;
  for var LArgs: TTSNode in TModern.Parts(ATemplate) do
    if LArgs.NodeType = 'genericArgs' then
      for var LArg: TTSNode in TModern.Parts(LArgs) do
        for var I: Integer:= 0 to Integer(LArg.ChildCount) - 1 do
        begin
          if LArg.Child(I).NodeType = ':' then Break;
          if TModern.IsName(LArg.Child(I)) then Result:= Result + [LArg.Child(I)];
        end;
end;

{ `TFoo<T> = class;`, or an interface. }
function IsTagOrForward(const ADecl: TTSNode): Boolean;
begin
  var LParts: TArray<TTSNode>:= TModern.Parts(ADecl);
  var LLast: TTSNode:= LParts[High(LParts)];
  if (LLast.NodeType = 'type') and (LLast.NamedChildCount = 1) then LLast:= LLast.NamedChild(0);
  Result:= (LLast.NodeType = 'declIntf') or ((LLast.NodeType = 'declClass') and (LLast.NamedChildCount = 1));
end;

{ Uses of ALowName in the routine bodies whose name has the part AOwner, e.g. `tfoo<`. }
function UsesInBodies(AUnit: TBugShapeUnit; const AOwner, ALowName: string): Integer;
begin
  Result:= 0;
  for var LProc: TTSNode in AUnit.Nodes('defProc') do
  begin
    var LHeader: TTSNode:= LProc.ChildByField('header');
    if LHeader.IsNull then Continue;
    var LName: TTSNode:= LHeader.ChildByField(F_NAME);
    if ContainsStr('.' + AUnit.Key(LName), '.' + AOwner) then
      Inc(Result, TModern.CountName(AUnit, LProc, ALowName) - TModern.CountName(AUnit, LName, ALowName));
  end;
end;

{ Checks one declaration whose name is ATemplate. The parameter itself is the one occurrence an unused one has. }
function CheckDeclaration(AUnit: TBugShapeUnit; const ADecl, ATemplate: TTSNode): TArray<TModernHit>;
begin
  Result:= nil;
  var LOwner: string:= AUnit.Key(ATemplate.NamedChild(0)) + '<';
  for var LParam: TTSNode in ParamNames(ATemplate) do
  begin
    var LName: string:= AUnit.Key(LParam);
    if TModern.CountName(AUnit, ADecl, LName) + UsesInBodies(AUnit, LOwner, LName) = 1 then
      Result:= Result + [TModern.Hit(AUnit, RULE_UNUSED_TYPE_PARAMETER, PLATFORM_SEVERITY, LParam,
        Format(MSG, [AUnit.Text(LParam), AUnit.Text(ATemplate)]))];
  end;
end;

function CheckUnusedTypeParam(AUnit: TBugShapeUnit): TArray<TModernHit>;
begin
  Result:= nil;
  for var LDecl: TTSNode in AUnit.Nodes('declType') do
  begin
    var LName: TTSNode:= LDecl.NamedChild(0);
    if (LName.NodeType = N_TEMPLATE) and not IsTagOrForward(LDecl) and not ContainsStr(AUnit.Text(LDecl), '{$') then
      Result:= Result + CheckDeclaration(AUnit, LDecl, LName);
  end;
  for var LDecl: TTSNode in AUnit.Nodes('declProc') do
  begin
    var LName: TTSNode:= LDecl.ChildByField(F_NAME);
    if LName.IsNull or (LName.NodeType <> N_TEMPLATE) or (LDecl.Parent.NodeType = 'defProc')
        or TModern.HasNode(LDecl, ['kVirtual', 'kDynamic', 'kOverride', 'kAbstract']) then Continue;
    Result:= Result + CheckDeclaration(AUnit, LDecl, LName);
  end;
end;

end.
