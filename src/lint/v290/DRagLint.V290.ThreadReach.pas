unit DRagLint.V290.ThreadReach;

{ The routines of one unit that the Execute of a thread class reaches. The index gives the class chain, the virtual flag and the
  directives; the parsed unit gives the bodies. Everything outside the unit ends a path. }

interface

uses
  System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  , DRagLint.V151.THRB.Support
  , DRagLint.Lint.RefTypeRules
  ;

type
  /// <summary>A routine on a call path.</summary>
  TReachedRoutine = record
    /// <summary>The defProc node.</summary>
    Def: TTSNode;
    /// <summary>The class whose members its code sees, lower case; '' for a unit-level routine.</summary>
    ClassKey: string;
    /// <summary>The routine name as written at its body.</summary>
    Name: string;
  end;

  /// <summary>Answers which bodies of the unit a place of thread code calls.</summary>
  /// <remarks>Holds nodes of the parse cache: use it while the lint of the file runs. Not thread-safe.</remarks>
  TThreadCodeReach = class  // dl:ok high-response@b299 -- REVIEWED 2026-12-25 RULES29: one resolver for every form of a call, split into a method per form; the count is the index and tree reads they need
  strict private
    FCtx: TV151FileCtx;
    FFile: TThrbFile;
    FReader: TExprTypeReader;
    FBodies: TObjectDictionary<string, TList<TTSNode>>; // 'class.method', 'routine' or '<start of the host>.nested' -> bodies
    FClasses: TDictionary<string, TSymbol>; // the classes of this unit, lower case
    FChains: TDictionary<string, TArray<string>>; // a class of this unit and its ancestors of this unit; '?' where another unit declares a class
    procedure AddBody(const ADef: TTSNode);
    function OneBody(const AKey: string; out ADef: TTSNode): Boolean;
    function MemberOf(const AClassKey, AName: string): TSymbol;
    function InChain(const AClassKey, AName: string; out AOwner: string): Boolean;
    function Nested(const AFrom: TTSNode; const AName: string; out ADef: TTSNode): Boolean;
    function Reached(const ADef: TTSNode): TReachedRoutine;
    function OfMethod(const AClassKey, ARoot, AName: string; AStatic: Boolean): TArray<TReachedRoutine>;
    function IsValueRead(const AIdent: TTSNode; const ADef: TTSNode): Boolean;
    function StepToAncestor(const AFrom: TReachedRoutine; var ATarget: TTSNode; var AClass: string): Boolean;
    function StepToReceiver(var ATarget: TTSNode; var AClass: string): Boolean;
  public
    /// <summary>Reads the bodies and classes of a unit.</summary>
    /// <param name="ACtx">The file being linted; needs a project index.</param>
    /// <param name="AFile">The parsed unit; not owned.</param>
    /// <param name="AReader">The type reader of the unit; not owned.</param>
    constructor Create(const ACtx: TV151FileCtx; const AFile: TThrbFile; const AReader: TExprTypeReader);
    destructor Destroy; override;
    /// <summary>The Execute bodies of the unit whose class the index proves to descend from TThread.</summary>
    function Roots: TArray<TReachedRoutine>;
    /// <summary>The ancestors of a class that a unit declares, nearest first, the class itself first.</summary>
    /// <param name="AClassKey">The class, lower case.</param>
    /// <returns>Only AClassKey for an unknown class; '?' stands for a class of another unit.</returns>
    function Chain(const AClassKey: string): TArray<string>;
    /// <summary>True when a field, variable, property or constant of the class or of an ancestor in any unit has the name.</summary>
    /// <param name="AClassKey">The class, lower case; '' gives False.</param>
    /// <param name="AName">The name, any case.</param>
    /// <returns>False for a method and for a class this unit does not declare.</returns>
    function IsMember(const AClassKey, AName: string): Boolean;
    /// <summary>The bodies of this unit that a node calls.</summary>
    /// <param name="ANode">A node of the body of AFrom: a statement, a call or an identifier.</param>
    /// <param name="AFrom">The routine that holds the node.</param>
    /// <param name="ARoot">The class whose Execute started the path, lower case: a virtual call runs its override.</param>
    /// <returns>nil when the node is no call, or calls something this unit does not hold or that is not certain (an overloaded
    /// name). Several for a virtual method that descendants of ARoot in this unit override.</returns>
    /// <remarks>Followed: a bare name, Self.X, TClass.X and Obj.X of a class of this unit, inherited X, with or without parentheses; a nested
    /// routine; a method of an ancestor in this unit; a function without parentheses where its value is read. A routine that is only
    /// named (an argument, a method pointer) is not called here.</remarks>
    function Callees(const ANode: TTSNode; const AFrom: TReachedRoutine; const ARoot: string): TArray<TReachedRoutine>;
  end;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , DRagLint.V151.CMP.Support
  , DRagLint.V270.ClassChain
  ;

const
  N_ROUTINE = 'defProc';
  N_CALL = 'exprCall';
  N_DOT = 'exprDot';
  N_IDENT = 'identifier';
  N_INHERITED = 'inherited';
  N_STATEMENT = 'statement';
  N_ASSIGN = 'assignment';
  F_LHS = 'lhs';
  F_RHS = 'rhs';
  F_ENTITY = 'entity';
  F_HEADER = 'header';
  F_NAME = 'name';
  F_TYPE = 'type';
  F_ARGS = 'args';
  NAME_SELF = 'self';
  NAME_EXECUTE = 'execute';
  THREAD_CLASS = 'tthread';
  ELSEWHERE = '?';
  VALUE_PARENTS: array[0..6] of string = ('exprBinary', 'if', 'ifElse', 'while', 'repeat', 'case', 'exprParens');

function ParentRoutine(const ANode: TTSNode): TTSNode;
begin
  Result:= ANode.Parent;
  while (not Result.IsNull) and (Result.NodeType <> N_ROUTINE) do Result:= Result.Parent;
end;

function HeaderName(const ADef: TTSNode): TTSNode;
begin
  Result:= ADef.ChildByField(F_HEADER);
  if not Result.IsNull then Result:= Result.ChildByField(F_NAME);
end;

constructor TThreadCodeReach.Create(const ACtx: TV151FileCtx; const AFile: TThrbFile; const AReader: TExprTypeReader);
begin
  inherited Create;
  FCtx:= ACtx;
  FFile:= AFile;
  FReader:= AReader;
  FBodies:= TObjectDictionary<string, TList<TTSNode>>.Create([doOwnsValues]);
  FClasses:= TDictionary<string, TSymbol>.Create;
  FChains:= TDictionary<string, TArray<string>>.Create;
  for var LSymbol: TSymbol in ACtx.Store.FindSymbolsByFile(ACtx.Path) do
    if (LSymbol.Kind = skClass) and not LSymbol.IsHelper and (LSymbol.EndLine > LSymbol.StartLine) then
      FClasses.AddOrSetValue(LowerCase(CmpLeaf(LSymbol.Name)), LSymbol);
  for var LNode: TTSNode in AFile.Nodes do
    if LNode.NodeType = N_ROUTINE then AddBody(LNode);
end;

destructor TThreadCodeReach.Destroy;
begin
  FChains.Free;
  FClasses.Free;
  FBodies.Free;
  inherited;
end;

procedure TThreadCodeReach.AddBody(const ADef: TTSNode);
begin
  var LName: TTSNode:= HeaderName(ADef);
  if LName.IsNull then Exit;
  var LKey: string:= FFile.Canon(LName);
  var LHost: TTSNode:= ParentRoutine(ADef);
  if not LHost.IsNull then LKey:= Format('%d.%s', [LHost.StartByte, LKey])
  else if LName.NodeType <> N_IDENT then LKey:= Reached(ADef).ClassKey + '.' + ThrbLeaf(LKey);
  var LList: TList<TTSNode>;
  if not FBodies.TryGetValue(LKey, LList) then
  begin
    LList:= TList<TTSNode>.Create;
    FBodies.Add(LKey, LList);
  end;
  LList.Add(ADef);
end;

function TThreadCodeReach.OneBody(const AKey: string; out ADef: TTSNode): Boolean;
begin
  ADef:= Default(TTSNode);
  var LList: TList<TTSNode>;
  Result:= FBodies.TryGetValue(AKey, LList) and (LList.Count = 1);
  if Result then ADef:= LList[0];
end;

{ A nested routine sees the members of the class of its outermost host. }
function TThreadCodeReach.Reached(const ADef: TTSNode): TReachedRoutine;
begin
  Result.Def:= ADef;
  Result.Name:= Trim(FFile.Text(HeaderName(ADef)));
  var LOuter: TTSNode:= ADef;
  while not ParentRoutine(LOuter).IsNull do LOuter:= ParentRoutine(LOuter);
  Result.ClassKey:= ThrbLeaf(ThrbReceiver(FFile.Canon(HeaderName(LOuter))));
end;

function TThreadCodeReach.Roots: TArray<TReachedRoutine>;
begin
  Result:= nil;
  for var LClass: string in FClasses.Keys do
  begin
    var LDef: TTSNode;
    if OneBody(LClass + '.' + NAME_EXECUTE, LDef) and (FReader.Descends(LClass, THREAD_CLASS) = tdYes) then Result:= Result + [Reached(LDef)];
  end;
end;

function TThreadCodeReach.Chain(const AClassKey: string): TArray<string>;
begin
  if FChains.TryGetValue(AClassKey, Result) then Exit;
  Result:= [AClassKey];
  var LClass: TSymbol;
  if FClasses.TryGetValue(AClassKey, LClass) then
    for var LAncestor: TChainClass in TClassChain.Make(FCtx.Store, FCtx.LibStore).Ancestors(LClass) do
    begin
      var LKey: string:= LowerCase(CmpLeaf(LAncestor.Symbol.Name));
      var LOwn: TSymbol;
      Result:= Result + [if FClasses.TryGetValue(LKey, LOwn) and (LAncestor.Store = FCtx.Store) and (LOwn.Id = LAncestor.Symbol.Id) then LKey else ELSEWHERE];
    end;
  FChains.Add(AClassKey, Result);
end;

function TThreadCodeReach.IsMember(const AClassKey, AName: string): Boolean;
begin
  Result:= False;
  var LClass: TSymbol;
  if not FClasses.TryGetValue(AClassKey, LClass) then Exit;
  var LChains: TClassChain:= TClassChain.Make(FCtx.Store, FCtx.LibStore);
  for var LOne: TChainClass in LChains.Classes(LClass.Name, FCtx.FileId) do
    if TClassChain.Member(LOne, AName).Kind in [skField, skVarDecl, skConstDecl, skProperty] then Exit(TClassChain.Member(LOne, AName).Id > 0);
end;

function TThreadCodeReach.MemberOf(const AClassKey, AName: string): TSymbol;
begin
  var LClass: TSymbol;
  Result:= if FClasses.TryGetValue(AClassKey, LClass) then FCtx.Store.FindChildSymbolByName(LClass.Id, AName) else Default(TSymbol);
end;

{ The nearest class of the chain that declares AName; False when none of this unit does. }
function TThreadCodeReach.InChain(const AClassKey, AName: string; out AOwner: string): Boolean;
begin
  AOwner:= '';
  for var LClass: string in Chain(AClassKey) do
    if (LClass <> ELSEWHERE) and (MemberOf(LClass, AName).Id > 0) then
    begin
      AOwner:= LClass;
      Exit(True);
    end;
  Result:= False;
end;

{ The bodies a call of method AName from code of AClassKey runs in a thread of class ARoot. AStatic: inherited X, no dispatch. }
function TThreadCodeReach.OfMethod(const AClassKey, ARoot, AName: string; AStatic: Boolean): TArray<TReachedRoutine>;
var
  LOwner: string;
  LRun  : string;
  LDef  : TTSNode;
begin
  Result:= nil;
  if not InChain(AClassKey, AName, LOwner) then Exit;
  if AStatic or not MemberOf(LOwner, AName).IsVirtual then
  begin
    if OneBody(LOwner + '.' + AName, LDef) then Result:= [Reached(LDef)];
    Exit;
  end;
  if not MatchStr(LOwner, Chain(ARoot)) then Exit; { another object: any override may run }
  if InChain(ARoot, AName, LRun) and MemberOf(LRun, AName).IsVirtual and OneBody(LRun + '.' + AName, LDef) then Result:= [Reached(LDef)];
  for var LClass: string in FClasses.Keys do
    if (LClass <> ARoot) and MatchStr(ARoot, Chain(LClass)) and ContainsText(MemberOf(LClass, AName).Directives, 'override')
      and (MemberOf(LClass, NAME_EXECUTE).Id = 0) and OneBody(LClass + '.' + AName, LDef) then Result:= Result + [Reached(LDef)];
end;

{ The routine nested in AFrom, or in a host of it, that a bare name means. }
function TThreadCodeReach.Nested(const AFrom: TTSNode; const AName: string; out ADef: TTSNode): Boolean;
begin
  var LHost: TTSNode:= AFrom;
  while not LHost.IsNull do
  begin
    if FBodies.ContainsKey(Format('%d.%s', [LHost.StartByte, AName])) then Exit(OneBody(Format('%d.%s', [LHost.StartByte, AName]), ADef));
    LHost:= ParentRoutine(LHost);
  end;
  ADef:= Default(TTSNode);
  Result:= False;
end;

{ True when the bare name AIdent calls the function ADef: its value is an operand, a condition, or goes into a variable of the
  type the function returns. A name that is only handed on (an argument, a method pointer, @Name) is no call. }
function TThreadCodeReach.IsValueRead(const AIdent, ADef: TTSNode): Boolean;
begin
  var LHeader: TTSNode:= ADef.ChildByField(F_HEADER);
  if LHeader.ChildByField(F_TYPE).IsNull or not LHeader.ChildByField(F_ARGS).IsNull then Exit(False);
  var LParent: TTSNode:= AIdent.Parent;
  if LParent.NodeType = 'exprUnary' then Exit(FFile.Canon(LParent.ChildByField('operator')) = 'not');
  if MatchStr(LParent.NodeType, VALUE_PARENTS) then Exit(True);
  var LLeaf: string;
  Result:= (LParent.NodeType = N_ASSIGN) and ThrbSameNode(LParent.ChildByField(F_RHS), AIdent) and FReader.TypeLeafOf(LParent.ChildByField(F_LHS), LLeaf)
    and SameText(LLeaf, CmpLeaf(FFile.Canon(LHeader.ChildByField(F_TYPE))));
end;

{ inherited; and inherited X(..): the search starts at the next ancestor. False when another unit declares that one. }
function TThreadCodeReach.StepToAncestor(const AFrom: TReachedRoutine; var ATarget: TTSNode; var AClass: string): Boolean;
begin
  var LChain: TArray<string>:= Chain(AClass);
  Result:= (Length(LChain) > 1) and (LChain[1] <> ELSEWHERE);
  if not Result then Exit;
  AClass:= LChain[1];
  ATarget:= if ATarget.NamedChildCount > 0 then ATarget.NamedChild(ATarget.NamedChildCount - 1) else HeaderName(AFrom.Def);
  if ATarget.NodeType = N_CALL then ATarget:= ATarget.ChildByField(F_ENTITY);
end;

{ Self.X, TClass.X, Obj.X: the class in front of the dot. False when this unit does not declare it. }
function TThreadCodeReach.StepToReceiver(var ATarget: TTSNode; var AClass: string): Boolean;
var
  LLeaf: string;
begin
  Result:= True;
  var LReceiver: string:= FFile.Canon(ATarget.ChildByField(F_LHS));
  if FClasses.ContainsKey(LReceiver) then AClass:= LReceiver
  else if LReceiver <> NAME_SELF then
  begin
    Result:= FReader.TypeLeafOf(ATarget.ChildByField(F_LHS), LLeaf) and FClasses.ContainsKey(LowerCase(LLeaf));
    if Result then AClass:= LowerCase(LLeaf);
  end;
  ATarget:= ATarget.ChildByField(F_RHS);
end;

function TThreadCodeReach.Callees(const ANode: TTSNode; const AFrom: TReachedRoutine; const ARoot: string): TArray<TReachedRoutine>;
var
  LDef  : TTSNode;
  LOwner: string;
begin
  Result:= nil;
  var LTarget: TTSNode:= Default(TTSNode);
  if (ANode.NodeType = N_STATEMENT) and (ANode.NamedChildCount > 0) then LTarget:= ANode.NamedChild(0)
  else if ANode.NodeType = N_CALL then LTarget:= ANode.ChildByField(F_ENTITY);
  var LIsRead: Boolean:= LTarget.IsNull and (ANode.NodeType = N_IDENT);
  if LIsRead then LTarget:= ANode;
  if LTarget.IsNull then Exit;
  var LClass: string:= AFrom.ClassKey;
  var LStatic: Boolean:= LTarget.NodeType = N_INHERITED;
  var LQualified: Boolean:= LTarget.NodeType = N_DOT;
  if LStatic and not StepToAncestor(AFrom, LTarget, LClass) then Exit;
  if LQualified and not StepToReceiver(LTarget, LClass) then Exit;
  var LName: string:= ThrbLeaf(FFile.Canon(LTarget));
  if (LName = '') or (LIsRead and not MatchStr(ANode.Parent.NodeType, VALUE_PARENTS) and (ANode.Parent.NodeType <> N_ASSIGN) and (ANode.Parent.NodeType <> 'exprUnary')) then Exit;
  if not (LStatic or LQualified) and Nested(AFrom.Def, LName, LDef) then Result:= [Reached(LDef)]
  else if (LClass <> '') and InChain(LClass, LName, LOwner) then
    Result:= OfMethod(LClass, ARoot, LName, LStatic)
  else if not (LStatic or LQualified) and not IsMember(LClass, LName) and OneBody(LName, LDef) then Result:= [Reached(LDef)];
  if LIsRead then
    for var LOne: TReachedRoutine in Result do
      if not IsValueRead(ANode, LOne.Def) then Exit(nil);
end;

end.
