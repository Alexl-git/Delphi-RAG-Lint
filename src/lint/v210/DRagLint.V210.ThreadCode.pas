unit DRagLint.V210.ThreadCode;

{ 2.1 thread rules, shared part: which code of one unit runs on a worker thread. A thread body starts at
    * Execute of a class the index proves descends from TThread,
    * an anonymous method passed to TThread.CreateAnonymousThread, TTask.Run / Create / Future or TParallel.For,
  and goes on into the routines of the same unit it calls by bare name or through Self (an overloaded name is not followed).
  Code inside a nested anonymous method is never part of a body: it may run on the main thread (Synchronize, Queue) or
  later, so the rules say nothing about it. }

interface

uses
  System.Generics.Collections
  , TreeSitter
  , DRagLint.Lint.RefTypeRules
  , DRagLint.V151.Api
  , DRagLint.V151.THRB.Support
  ;

type
  /// <summary>How a piece of code gets onto a worker thread.</summary>
  /// <remarks>
  /// tbkTask is TTask.Run / Create / Future; tbkAnonymous is TThread.CreateAnonymousThread.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V210.ThreadCode.pas), DRagLint.V210.ThreadCode.TThreadCode.BodyFrom (DRagLint.V210.ThreadCode.pas), DRagLint.V210.ThreadCode.TThreadCode.CollectBodies (DRagLint.V210.ThreadCode.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TThreadBodyKind = (tbkExecute, tbkAnonymous, tbkTask, tbkParallelFor);

  /// <summary>One routine or anonymous method that runs on a worker thread.</summary>
  /// <remarks>
  /// Plain data; the node is valid while the unit's parse tree is.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V210.ThreadCode.pas) ?, declaration (DRagLint.V210.ThreadRules.pas) ?, DRagLint.V210.ThreadCode.HasPart (DRagLint.V210.ThreadCode.pas) ?, DRagLint.V210.ThreadCode.TThreadCode.BodyFrom (DRagLint.V210.ThreadCode.pas), DRagLint.V210.ThreadRules.TThreadChecks.InitialisesCom (DRagLint.V210.ThreadRules.pas) ? (+5 more)</para>
  /// <para>Used in units: DRagLint.V210.ThreadCode, DRagLint.V210.ThreadRules</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TThreadPart = record
    /// <summary>The defProc or lambda node.</summary>
    Scope: TTSNode;
    /// <summary>Lower-case name of the class whose members a bare name can mean; '' for a plain routine.</summary>
    ClassKey: string;
    /// <summary>The call path from the start of the body, for messages.</summary>
    Path: string;
    /// <summary>Calls between the start of the body and this part.</summary>
    Depth: Integer;
    /// <summary>True when this part or one on the way to it takes a lock.</summary>
    Locked: Boolean;
  end;

  /// <summary>One thread body: its start and every routine of the unit it reaches.</summary>
  TThreadBody = record
    /// <summary>How the body gets onto its thread.</summary>
    Kind: TThreadBodyKind;
    /// <summary>The start first, then the routines it reaches, nearest first.</summary>
    Parts: TArray<TThreadPart>;
  end;

  /// <summary>The thread bodies of one unit, with the type and name questions the thread rules ask.</summary>
  /// <remarks>
  /// Not thread-safe; one instance per linted file. Reads the index, never writes it.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V210.ThreadRules.pas) ?, DRagLint.V210.ThreadRules.TThreadChecks.Create (DRagLint.V210.ThreadRules.pas), DRagLint.V210.ThreadRules.WithoutLimit (DRagLint.V210.ThreadRules.pas) ?</para>
  /// <para>Used in units: DRagLint.V210.ThreadRules</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TThreadCode = class  // dl:ok high-response@faaf -- REVIEWED 2026-12-20: one reader of the thread bodies of a unit; the rules share its type and name questions
  strict private
    FSource: TThrbFile;
    FReader: TExprTypeReader;
    FRoutines: TObjectDictionary<string, TList<TTSNode>>;
    FBodies: TArray<TThreadBody>;
    procedure CollectRoutines;
    procedure CollectBodies;
    function RoutineKey(const ADef: TTSNode; out AClassKey: string): string;
    function CalleeOf(const ANode: TTSNode; const AClassKey: string; out ADef: TTSNode): Boolean;
    function BodyFrom(AKind: TThreadBodyKind; const AScope: TTSNode; const AClassKey, APath: string): TThreadBody;
  public
    /// <summary>Reads the unit of ACtx and finds its thread bodies.</summary>
    /// <param name="ACtx">The file being linted; Store must not be nil.</param>
    constructor Create(const ACtx: TV151FileCtx);
    /// <summary>Frees the file model and the type reader.</summary>
    destructor Destroy; override;
    /// <summary>False when the unit does not parse or the index has no type facts: no rule may report.</summary>
    /// <returns>True when Bodies and the type questions can be used.</returns>
    function Ready: Boolean;
    /// <summary>The source model of the unit.</summary>
    property Source: TThrbFile read FSource;
    /// <summary>The thread bodies in source order of their starts (Execute bodies first).</summary>
    property Bodies: TArray<TThreadBody> read FBodies;
    /// <summary>The nodes of a part: the body of a routine, the whole of an anonymous method, without anything inside a nested routine or anonymous method.</summary>
    /// <param name="AScope">A defProc or lambda node.</param>
    /// <returns>The nodes in source order; AScope itself is not among them.</returns>
    class function NodesOf(const AScope: TTSNode): TArray<TTSNode>; static;
    /// <summary>The name a call node calls.</summary>
    /// <param name="ANode">Any node.</param>
    /// <returns>Lower-case dotted name without `self.`, blanks and generics; '' when ANode is no call. A bare or dotted
    /// name that is a whole statement counts as a call.</returns>
    function CallName(const ANode: TTSNode): string;
    /// <summary>Whether a type is, or descends from, a class.</summary>
    /// <param name="ATypeLeaf">Type name without unit and generics.</param>
    /// <param name="AAncestors">Class names.</param>
    /// <returns>True only when the index proves it for one of AAncestors; unknown is False.</returns>
    function Descends(const ATypeLeaf: string; const AAncestors: array of string): Boolean;
    /// <summary>Whether the static type of an expression is, or descends from, a class.</summary>
    /// <param name="ANode">The expression.</param>
    /// <param name="AAncestors">Class names.</param>
    /// <returns>True only when the index knows the type and proves the ancestry.</returns>
    function IsOfType(const ANode: TTSNode; const AAncestors: array of string): Boolean;
    /// <summary>Whether the static type of an expression is one type and not a descendant.</summary>
    /// <param name="ANode">The expression.</param>
    /// <param name="ATypeLeaf">Type name without unit and generics.</param>
    /// <returns>True only when the index knows the type and it has that name.</returns>
    function IsExactly(const ANode: TTSNode; const ATypeLeaf: string): Boolean;
    /// <summary>The routine a node stands in and its class.</summary>
    /// <param name="ANode">Any node.</param>
    /// <param name="AClassKey">Out: lower-case class name of the method around ANode; '' outside a method.</param>
    /// <returns>The innermost defProc around ANode; a null node outside any routine.</returns>
    function RoutineAt(const ANode: TTSNode; out AClassKey: string): TTSNode;
    /// <summary>Whether a name is declared by a routine or anonymous method around a node.</summary>
    /// <param name="ANode">Where the name is used.</param>
    /// <param name="AName">Lower-case name.</param>
    /// <returns>True for a parameter, a local variable or constant, and an inline variable.</returns>
    function IsLocalAt(const ANode: TTSNode; const AName: string): Boolean;
  end;

/// <summary>Whether a text is one of a list.</summary>
/// <param name="AText">Text to look for; compared as it is.</param>
/// <param name="AList">The list.</param>
/// <returns>True when AList has AText.</returns>
function ThcInList(const AText: string; const AList: array of string): Boolean;

implementation

uses
  System.SysUtils
  , DRagLint.Diagnostics.ParseCache
  ;

const
  N_CALL = 'exprCall';
  N_DOT = 'exprDot';
  N_IDENT = 'identifier';
  N_STATEMENT = 'statement';
  N_ROUTINE = 'defProc';
  N_LAMBDA = 'lambda';
  N_GENERIC_DOT = 'genericDot';
  F_LHS = 'lhs';
  F_RHS = 'rhs';
  F_ENTITY = 'entity';
  F_HEADER = 'header';
  F_NAME = 'name';
  F_BODY = 'body';
  METHOD_EXECUTE = '.execute';
  CLASS_THREAD = 'tthread';
  CALL_ANONYMOUS = 'tthread.createanonymousthread';
  PATH_SEP = ' -> ';
  MAX_CALL_DEPTH = 8;

function ThcInList(const AText: string; const AList: array of string): Boolean;
begin
  Result:= False;
  for var S: string in AList do
    if S = AText then Exit(True);
end;

{ TThreadCode }

constructor TThreadCode.Create(const ACtx: TV151FileCtx);
begin
  inherited Create;
  FRoutines:= TObjectDictionary<string, TList<TTSNode>>.Create([doOwnsValues]);
  FSource:= TThrbFile.Create(ACtx.Path, ACtx.Store, ACtx.FileId, ACtx.LibStore);
  if not FSource.Ok then Exit;
  FReader:= TExprTypeReader.Create(ACtx.Store, ACtx.LibStore, ACtx.FileId, TAstParseCache.Get(ACtx.Path).Src);
  if not FReader.Ready then Exit;
  CollectRoutines;
  CollectBodies;
end;

destructor TThreadCode.Destroy;
begin
  FReader.Free;
  FSource.Free;
  FRoutines.Free;
  inherited;
end;

function TThreadCode.Ready: Boolean;
begin
  Result:= FSource.Ok and FReader.Ready;
end;

{ 'class.method' or 'routine', lower case; '' when the header has no plain name. }
function TThreadCode.RoutineKey(const ADef: TTSNode; out AClassKey: string): string;
begin
  Result:= '';
  AClassKey:= '';
  var LHeader: TTSNode:= ADef.ChildByField(F_HEADER);
  if LHeader.IsNull then Exit;
  var LName: TTSNode:= LHeader.ChildByField(F_NAME);
  if LName.IsNull then Exit;
  if LName.NodeType = N_GENERIC_DOT then
  begin
    AClassKey:= ThrbLeaf(FSource.Canon(LName.ChildByField(F_LHS)));
    Result:= AClassKey + '.' + FSource.Canon(LName.ChildByField(F_RHS));
  end
  else if LName.NodeType = N_IDENT then Result:= FSource.Canon(LName);
end;

procedure TThreadCode.CollectRoutines;
begin
  for var N: TTSNode in FSource.Nodes do
    if N.NodeType = N_ROUTINE then
    begin
      var LClass: string;
      var LKey: string:= RoutineKey(N, LClass);
      if LKey = '' then Continue;
      var LList: TList<TTSNode>;
      if not FRoutines.TryGetValue(LKey, LList) then
      begin
        LList:= TList<TTSNode>.Create;
        FRoutines.Add(LKey, LList);
      end;
      LList.Add(N);
    end;
end;

procedure TThreadCode.CollectBodies;
begin
  for var N: TTSNode in FSource.Nodes do
  begin
    var LClass: string;
    if N.NodeType = N_ROUTINE then
    begin
      if RoutineKey(N, LClass).EndsWith(METHOD_EXECUTE) and Descends(LClass, [CLASS_THREAD]) then
        FBodies:= FBodies + [BodyFrom(tbkExecute, N, LClass, Trim(FSource.Text(N.ChildByField(F_HEADER).ChildByField(F_NAME))))];
    end
    else if N.NodeType = N_LAMBDA then
    begin
      var LCall: TTSNode;
      var LKind: TThreadBodyKind;
      case ThrbLambdaKind(FSource, N, LCall) of
        tlkParallelFor: LKind:= tbkParallelFor;
        tlkTask, tlkTaskInLoop:
          LKind:= if FSource.Canon(LCall.ChildByField(F_ENTITY)) = CALL_ANONYMOUS then tbkAnonymous else tbkTask;
      else
        Continue;
      end;
      RoutineAt(N, LClass);
      FBodies:= FBodies + [BodyFrom(LKind, N, LClass, Trim(FSource.Text(LCall.ChildByField(F_ENTITY))))];
    end;
  end;
end;

function HasPart(const AParts: TList<TThreadPart>; const ADef: TTSNode): Boolean;
begin
  Result:= False;
  for var P: TThreadPart in AParts do
    if ThrbSameNode(P.Scope, ADef) then Exit(True);
end;

{ The one routine of this unit a bare or Self call in a part of AClassKey names. }
function TThreadCode.CalleeOf(const ANode: TTSNode; const AClassKey: string; out ADef: TTSNode): Boolean;
begin
  Result:= False;
  ADef:= Default(TTSNode);
  var LName: string:= CallName(ANode);
  if (LName = '') or LName.Contains('.') or IsLocalAt(ANode, LName) then Exit;
  var LList: TList<TTSNode>:= nil;
  if ((AClassKey = '') or not FRoutines.TryGetValue(AClassKey + '.' + LName, LList)) and not FRoutines.TryGetValue(LName, LList) then Exit;
  Result:= LList.Count = 1;
  if Result then ADef:= LList[0];
end;

function TThreadCode.BodyFrom(AKind: TThreadBodyKind; const AScope: TTSNode; const AClassKey, APath: string): TThreadBody;
begin
  Result:= Default(TThreadBody);
  Result.Kind:= AKind;
  var LParts: TList<TThreadPart>:= TList<TThreadPart>.Create;
  try
    var LPart: TThreadPart:= Default(TThreadPart);
    LPart.Scope:= AScope;
    LPart.ClassKey:= AClassKey;
    LPart.Path:= APath;
    LParts.Add(LPart);
    var I: Integer:= 0;
    while I < LParts.Count do
    begin
      LPart:= LParts[I];
      var LNodes: TArray<TTSNode>:= NodesOf(LPart.Scope);
      for var N: TTSNode in LNodes do LPart.Locked:= LPart.Locked or ((CallName(N) <> '') and ThrbTakesLock(FSource, N));
      LParts[I]:= LPart;
      Inc(I);
      if LPart.Depth >= MAX_CALL_DEPTH then Continue;
      for var N: TTSNode in LNodes do
      begin
        var LDef: TTSNode;
        if not CalleeOf(N, LPart.ClassKey, LDef) or HasPart(LParts, LDef) then Continue;
        var LNext: TThreadPart:= Default(TThreadPart);
        LNext.Scope:= LDef;
        RoutineKey(LDef, LNext.ClassKey);
        LNext.Path:= LPart.Path + PATH_SEP + ThrbLeaf(Trim(FSource.Text(LDef.ChildByField(F_HEADER).ChildByField(F_NAME))));
        LNext.Depth:= LPart.Depth + 1;
        LNext.Locked:= LPart.Locked;
        LParts.Add(LNext);
      end;
    end;
    Result.Parts:= LParts.ToArray;
  finally
    LParts.Free;
  end;
end;

class function TThreadCode.NodesOf(const AScope: TTSNode): TArray<TTSNode>;
var
  LOut: TList<TTSNode>;

  procedure Visit(const ANode: TTSNode);
  begin
    if ANode.IsNull or (ANode.NodeType = N_LAMBDA) or (ANode.NodeType = N_ROUTINE) then Exit;
    LOut.Add(ANode);
    for var I: Integer:= 0 to ANode.NamedChildCount - 1 do Visit(ANode.NamedChild(I));
  end;

begin
  LOut:= TList<TTSNode>.Create;
  try
    { of a routine only the body: its header and declarations are not code that runs }
    var LFrom: TTSNode:= if AScope.NodeType = N_ROUTINE then AScope.ChildByField(F_BODY) else AScope;
    if not LFrom.IsNull then
      for var I: Integer:= 0 to LFrom.NamedChildCount - 1 do Visit(LFrom.NamedChild(I));
    Result:= LOut.ToArray;
  finally
    LOut.Free;
  end;
end;

function TThreadCode.CallName(const ANode: TTSNode): string;
begin
  Result:= '';
  if ANode.NodeType = N_CALL then Exit(FSource.Canon(ANode.ChildByField(F_ENTITY)));
  if (ANode.NodeType <> N_DOT) and (ANode.NodeType <> N_IDENT) then Exit;
  var LParent: TTSNode:= ANode.Parent;
  if (not LParent.IsNull) and (LParent.NodeType = N_STATEMENT) then Result:= FSource.Canon(ANode);
end;

function TThreadCode.Descends(const ATypeLeaf: string; const AAncestors: array of string): Boolean;
begin
  Result:= False;
  if ATypeLeaf = '' then Exit;
  for var S: string in AAncestors do
    if SameText(ATypeLeaf, S) or (FReader.Descends(ATypeLeaf, S) = tdYes) then Exit(True);
end;

function TThreadCode.IsOfType(const ANode: TTSNode; const AAncestors: array of string): Boolean;
begin
  var LLeaf: string;
  Result:= (not ANode.IsNull) and FReader.TypeLeafOf(ANode, LLeaf) and Descends(LLeaf, AAncestors);
end;

function TThreadCode.IsExactly(const ANode: TTSNode; const ATypeLeaf: string): Boolean;
begin
  var LLeaf: string;
  Result:= (not ANode.IsNull) and FReader.TypeLeafOf(ANode, LLeaf) and SameText(LLeaf, ATypeLeaf);
end;

function TThreadCode.RoutineAt(const ANode: TTSNode; out AClassKey: string): TTSNode;
begin
  AClassKey:= '';
  Result:= Default(TTSNode);
  var LUp: TTSNode:= ANode.Parent;
  while not LUp.IsNull do
  begin
    if LUp.NodeType = N_ROUTINE then
    begin
      if Result.IsNull then Result:= LUp;
      { a nested routine has no class of its own: the method around it has }
      RoutineKey(LUp, AClassKey);
      if AClassKey <> '' then Exit;
    end;
    LUp:= LUp.Parent;
  end;
end;

function TThreadCode.IsLocalAt(const ANode: TTSNode; const AName: string): Boolean;
begin
  var LNames: TList<string>:= TList<string>.Create;
  try
    var LUp: TTSNode:= ANode.Parent;
    while not LUp.IsNull do
    begin
      if (LUp.NodeType = N_ROUTINE) or (LUp.NodeType = N_LAMBDA) then ThrbDeclaredNames(FSource, LUp, LNames);
      LUp:= LUp.Parent;
    end;
    Result:= LNames.Contains(AName);
  finally
    LNames.Free;
  end;
end;

end.