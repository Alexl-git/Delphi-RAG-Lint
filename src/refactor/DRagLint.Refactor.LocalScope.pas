unit DRagLint.Refactor.LocalScope;

/// <summary>Tells which occurrences of one name inside a routine belong to which declaration, by the scope rules of the compiler.</summary>

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  TreeSitter;

type
  /// <summary>Bytes AFrom up to, and without, ATo of the source.</summary>
  TByteSpan = record
    /// <summary>First byte.</summary>
    AFrom: Integer;
    /// <summary>The byte behind the last one.</summary>
    ATo: Integer;
    /// <summary>True when the byte lies in the span.</summary>
    /// <param name="AByte">0-based offset in the source.</param>
    /// <returns>The answer.</returns>
    function Holds(AByte: Integer): Boolean;
    /// <summary>The span of a node.</summary>
    /// <param name="ANode">A node of the tree; not null.</param>
    /// <returns>First byte and the byte behind the last one.</returns>
    class function Of_(const ANode: TTSNode): TByteSpan; static;
  end;

  /// <summary>One declaration of the name inside the routine.</summary>
  TLocalDeclaration = record
    /// <summary>The block, routine, loop or handler the declaration is good for.</summary>
    Scope: TByteSpan;
    /// <summary>First byte that can use it: a use before it means another symbol.</summary>
    VisibleFrom: Integer;
  end;

  /// <summary>One identifier with the name that is no member, field name, named argument or parameter of a mere type.</summary>
  TLocalOccurrence = record
    /// <summary>The identifier.</summary>
    Node: TTSNode;
    /// <summary>Index of the scope it belongs to, -1 for a symbol from outside the routine.</summary>
    Scope: Integer;
    /// <summary>True for a use under a `with`: a member of its target answers before any local, also before one declared inside the `with`.</summary>
    InWith: Boolean;
  end;

  /// <summary>All places of one name in one routine, each with the scope it belongs to.</summary>
  /// <remarks>Measured with dcc64 37.0: a name of a var section, an inline variable and a loop variable are seen only behind their own
  /// declaration (the bounds of a loop and an initial value still mean the outer symbol); an inline variable ends with its block, before the
  /// condition of `until`; `on E:` ends with its handler. Not thread-safe. The nodes belong to the tree of the caller.</remarks>
  TLocalNameMap = class
  strict private
    FSource: TBytes;
    FName: string;
    FRoot: TTSNode;
    FScopes: TList<TLocalDeclaration>;
    FOccurrences: TList<TLocalOccurrence>;
    FAsm: TList<TByteSpan>;
    FWith: TList<TByteSpan>;
    function IsName(const ANode: TTSNode): Boolean;
    function Declare(const AScope: TByteSpan; AVisibleFrom: Integer): Integer;
    procedure AddDeclaration(const ANode: TTSNode; const AScope: TByteSpan; AVisibleFrom: Integer);
    procedure AddNames(const ADecl: TTSNode; const AScope: TByteSpan; AVisibleFrom: Integer);
    procedure CollectArgs(const AArgs: TTSNode; const AScope, ABlock, ARoutine: TByteSpan; AVisibleFrom, AWith: Integer; ADeclares: Boolean);
    procedure CollectChildren(const ANode: TTSNode; const ABlock, ARoutine: TByteSpan; AWith: Integer; AInClass: Boolean);
    procedure CollectDeclaration(const ANode: TTSNode; const ABlock, ARoutine: TByteSpan; AWith: Integer; AInClass: Boolean);
    procedure CollectLoop(const ANode: TTSNode; const ARoutine: TByteSpan; AWith: Integer);
    function HasResult(const AHead: TTSNode): Boolean;
    procedure CollectRoutine(const ANode: TTSNode; const ABlock, ARoutine: TByteSpan; AWith: Integer);
    procedure CollectGeneric(const ANode: TTSNode; const ABlock, ARoutine: TByteSpan; AWith: Integer; AInClass: Boolean);
    procedure CollectHandler(const ANode: TTSNode; const ARoutine: TByteSpan; AWith: Integer);
    procedure CollectAssignment(const ANode: TTSNode; const ABlock, ARoutine: TByteSpan; AWith: Integer; AInClass: Boolean);
    procedure Collect(const ANode: TTSNode; const ABlock, ARoutine: TByteSpan; AWith: Integer; AInClass: Boolean);
  public
    /// <summary>Reads the routine.</summary>
    /// <param name="ASource">The UTF-8 bytes the tree was made from.</param>
    /// <param name="ARoot">The outermost routine, or the block of a program.</param>
    /// <param name="AName">The name; an `&amp;` in front does not count.</param>
    /// <param name="AHeadingDeclares">True when the heading of the class has a parameter of that name and the implementation repeats no parameters.</param>
    constructor Create(const ASource: TBytes; const ARoot: TTSNode; const AName: string; AHeadingDeclares: Boolean);
    destructor Destroy; override;
    /// <summary>The scope a use of the name at a place belongs to.</summary>
    /// <param name="AByte">0-based offset in the source.</param>
    /// <returns>Index of the scope, -1 for a symbol from outside.</returns>
    function ScopeAt(AByte: Integer): Integer;
    /// <summary>The innermost scope around a place that declares the name, also in front of the declaration.</summary>
    /// <param name="AByte">0-based offset in the source.</param>
    /// <returns>Index of the scope, -1 when none is around the place.</returns>
    /// <remarks>For text of a branch that the tree does not hold: a second declaration may stand there.</remarks>
    function ScopeAround(AByte: Integer): Integer;
    /// <summary>The bytes of a scope.</summary>
    /// <param name="AIndex">Index of the scope.</param>
    /// <returns>First byte and the byte behind the last one.</returns>
    function SpanOf(AIndex: Integer): TByteSpan;
    /// <summary>True when the place lies in the text of an `asm` block.</summary>
    /// <param name="AByte">0-based offset in the source.</param>
    /// <returns>The answer.</returns>
    function InAsm(AByte: Integer): Boolean;
    /// <summary>True when the place lies under a `with`.</summary>
    /// <param name="AByte">0-based offset in the source.</param>
    /// <returns>The answer.</returns>
    function InWith(AByte: Integer): Boolean;
    /// <summary>The places, in no fixed order.</summary>
    property Occurrences: TList<TLocalOccurrence> read FOccurrences;
    /// <summary>True when the routine has an `asm` block.</summary>
    function HasAsm: Boolean;
  end;

/// <summary>True when two nodes of one tree are not the same node.</summary>
/// <param name="ALeft">A node.</param>
/// <param name="ARight">Another one.</param>
/// <returns>The answer. The node record has an operator for equality only.</returns>
function IsOther(const ALeft, ARight: TTSNode): Boolean;

/// <summary>True for a word that the built-in assembler reads as a register, a size or an operator, and never as a local.</summary>
/// <param name="AName">The word, any case.</param>
/// <returns>The answer.</returns>
function IsAsmWord(const AName: string): Boolean;

implementation

uses
  System.Math,
  System.StrUtils;

const
  NODE_IDENTIFIER = 'identifier';
  NODE_ROUTINE = 'defProc';
  NODE_INLINE_VAR = 'varAssignDef';
  NAME_RESULT = 'Result';
  GENERIC_NODES: array[0..2] of string = ('exprTpl', 'typerefTpl', 'genericTpl');
  SHORT_REGISTER = 3; { length of mm0, cr0, dr7 }
  HEAD_WORDS = 64; { bytes that hold class function }
  FIELD_NAME = 'name';
  FIELD_TYPE = 'type';
  FIELD_ARGS = 'args';
  FIELD_BODY = 'body';
  { a declaration of one of these is good until the end of the node }
  BLOCK_NODES: array of string = ['block', 'statements', 'case', 'exceptionElse', 'initialization', 'finalization'];
  DECLARATION_NODES: array of string = ['declVar', 'declConst', 'declType', 'declLabel', 'declEnumValue', 'declField', 'declVariant', 'declProp', 'declProc',
    'declProcRef', 'constInline', 'varDef', 'recInitializerField', 'exprArgNamed'];
  ASM_WORDS: array of string = ['al', 'ah', 'ax', 'eax', 'rax', 'bl', 'bh', 'bx', 'ebx', 'rbx', 'cl', 'ch', 'cx', 'ecx', 'rcx', 'dl', 'dh', 'dx', 'edx', 'rdx',
    'si', 'esi', 'rsi', 'sil', 'di', 'edi', 'rdi', 'dil', 'bp', 'ebp', 'rbp', 'bpl', 'sp', 'esp', 'rsp', 'spl', 'cs', 'ds', 'es', 'fs', 'gs', 'ss', 'st',
    'byte', 'word', 'dword', 'qword', 'tbyte', 'ptr', 'offset', 'type', 'low', 'high', 'mod', 'and', 'or', 'not', 'xor', 'shl', 'shr', 'vmtoffset', 'dmtindex',
    'r8', 'r9', 'r10', 'r11', 'r12', 'r13', 'r14', 'r15'];

function IsOther(const ALeft, ARight: TTSNode): Boolean;
begin
  var Same: Boolean:= ALeft = ARight;
  Result:= not Same;
end;

function IsAsmWord(const AName: string): Boolean;
begin
  Result:= MatchText(AName, ASM_WORDS) or StartsText('xmm', AName) or StartsText('ymm', AName) or StartsText('zmm', AName);
  if Result or (Length(AName) <> SHORT_REGISTER) then Exit;
  Result:= StartsText('mm', AName) or StartsText('cr', AName) or StartsText('dr', AName); { mm0, cr0, dr7 }
end;

{ TByteSpan }

function TByteSpan.Holds(AByte: Integer): Boolean;
begin
  Result:= (AByte >= AFrom) and (AByte < ATo);
end;

class function TByteSpan.Of_(const ANode: TTSNode): TByteSpan;
begin
  Result.AFrom:= Integer(ANode.StartByte);
  Result.ATo:= Integer(ANode.EndByte);
end;

{ TLocalNameMap }

constructor TLocalNameMap.Create(const ASource: TBytes; const ARoot: TTSNode; const AName: string; AHeadingDeclares: Boolean);
begin
  inherited Create;
  FSource:= ASource;
  FRoot:= ARoot;
  FName:= AName.TrimLeft(['&']);
  FScopes:= TList<TLocalDeclaration>.Create;
  FOccurrences:= TList<TLocalOccurrence>.Create;
  FAsm:= TList<TByteSpan>.Create;
  FWith:= TList<TByteSpan>.Create;
  var Span: TByteSpan:= TByteSpan.Of_(ARoot);
  if AHeadingDeclares then
  begin
    var Header: TTSNode:= ARoot.ChildByField('header');
    if not Header.IsNull then Declare(Span, Integer(Header.EndByte));
  end;
  if ARoot.NodeType = NODE_ROUTINE then CollectRoutine(ARoot, Span, Span, 0)
  else CollectChildren(ARoot, Span, Span, 0, False);
  for var I: Integer:= 0 to FOccurrences.Count - 1 do
  begin
    var Place: TLocalOccurrence:= FOccurrences[I];
    if Place.Scope >= 0 then Continue;
    Place.Scope:= ScopeAt(Integer(Place.Node.StartByte));
    FOccurrences[I]:= Place;
  end;
end;

destructor TLocalNameMap.Destroy;
begin
  FWith.Free;
  FAsm.Free;
  FOccurrences.Free;
  FScopes.Free;
  inherited;
end;

function TLocalNameMap.IsName(const ANode: TTSNode): Boolean;
begin
  if ANode.IsNull or (ANode.NodeType <> NODE_IDENTIFIER) then Exit(False);
  var Start: Integer:= Integer(ANode.StartByte);
  Result:= SameText(TEncoding.UTF8.GetString(FSource, Start, Integer(ANode.EndByte) - Start).Trim.TrimLeft(['&']), FName);
end;

function TLocalNameMap.Declare(const AScope: TByteSpan; AVisibleFrom: Integer): Integer;
begin
  Result:= FScopes.Count - 1;
  while (Result >= 0) and ((FScopes[Result].Scope.AFrom <> AScope.AFrom) or (FScopes[Result].Scope.ATo <> AScope.ATo)) do Dec(Result);
  var Decl: TLocalDeclaration;
  Decl.Scope:= AScope;
  Decl.VisibleFrom:= AVisibleFrom;
  if Result < 0 then Result:= FScopes.Add(Decl)
  else if AVisibleFrom < FScopes[Result].VisibleFrom then FScopes[Result]:= Decl;
end;

procedure TLocalNameMap.AddDeclaration(const ANode: TTSNode; const AScope: TByteSpan; AVisibleFrom: Integer);
begin
  if not IsName(ANode) then Exit;
  var Place: TLocalOccurrence;
  Place.Node:= ANode;
  Place.Scope:= Declare(AScope, AVisibleFrom);
  Place.InWith:= False;
  FOccurrences.Add(Place);
end;

{ The names of `A, B: T`: the identifiers ahead of the type. }
procedure TLocalNameMap.AddNames(const ADecl: TTSNode; const AScope: TByteSpan; AVisibleFrom: Integer);
begin
  for var I: Integer:= 0 to ADecl.NamedChildCount - 1 do
  begin
    var Child: TTSNode:= ADecl.NamedChild(I);
    if Child.NodeType = NODE_IDENTIFIER then AddDeclaration(Child, AScope, if AVisibleFrom >= 0 then AVisibleFrom else Integer(Child.EndByte))
    else if (Child.NodeType = FIELD_TYPE) or (Child.NodeType = 'subrangeType') then Break;
  end;
end;

{ The types and default values of a parameter list mean symbols from outside; the names are declared, or belong to a mere type. }
procedure TLocalNameMap.CollectArgs(const AArgs: TTSNode; const AScope, ABlock, ARoutine: TByteSpan; AVisibleFrom, AWith: Integer; ADeclares: Boolean);
begin
  if AArgs.IsNull then Exit;
  for var K: Integer:= 0 to AArgs.NamedChildCount - 1 do
  begin
    var Arg: TTSNode:= AArgs.NamedChild(K);
    if Arg.NodeType <> 'declArg' then Continue;
    if ADeclares then AddNames(Arg, AScope, AVisibleFrom);
    for var J: Integer:= 0 to Arg.NamedChildCount - 1 do
      if Arg.NamedChild(J).NodeType <> NODE_IDENTIFIER then Collect(Arg.NamedChild(J), ABlock, ARoutine, AWith, False);
  end;
end;

procedure TLocalNameMap.CollectChildren(const ANode: TTSNode; const ABlock, ARoutine: TByteSpan; AWith: Integer; AInClass: Boolean);
begin
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do Collect(ANode.NamedChild(I), ABlock, ARoutine, AWith, AInClass);
end;

procedure TLocalNameMap.CollectDeclaration(const ANode: TTSNode; const ABlock, ARoutine: TByteSpan; AWith: Integer; AInClass: Boolean);
begin
  var Kind: string:= ANode.NodeType;
  var Names: Integer:= 0; { the identifiers ahead of this byte are the names }
  var TypeNode: TTSNode:= ANode.ChildByField(FIELD_TYPE);
  var NameNode: TTSNode:= ANode.ChildByField(FIELD_NAME);
  if (Kind = 'declVar') or (Kind = 'varDef') then
  begin
    if Kind = 'varDef' then AddNames(ANode, ABlock, -1)
    else if not AInClass then AddNames(ANode, ARoutine, -1);
    if not TypeNode.IsNull then Names:= Integer(TypeNode.StartByte);
  end
  else if (Kind = 'declField') or (Kind = 'declVariant') then
  begin
    if not TypeNode.IsNull then Names:= Integer(TypeNode.StartByte);
  end
  else if not NameNode.IsNull then Names:= Integer(NameNode.EndByte);

  if Kind = 'constInline' then AddDeclaration(NameNode, ABlock, Integer(ANode.EndByte))
  else if (Kind = 'declEnumValue') or not AInClass and MatchStr(Kind, ['declType', 'declLabel', 'declProc']) then
    AddDeclaration(NameNode, ARoutine, Names)
  else if (Kind = 'declConst') and not AInClass then { the value of a typed constant may name the constant }
    AddDeclaration(NameNode, ARoutine, Integer(if TypeNode.IsNull then ANode.EndByte else TypeNode.EndByte));

  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
  begin
    var Child: TTSNode:= ANode.NamedChild(I);
    if Integer(Child.StartByte) < Names then Continue;
    if Child.NodeType = 'declArgs' then CollectArgs(Child, ABlock, ABlock, ARoutine, 0, AWith, False)
    else if (Kind = 'declProp') and (Child.NodeType <> FIELD_TYPE) then Continue { the accessors are members }
    else Collect(Child, ABlock, ARoutine, AWith, AInClass);
  end;
end;

{ `for var I:= A to B do` and `for var X in Y do`: I is known in the body only. }
procedure TLocalNameMap.CollectLoop(const ANode: TTSNode; const ARoutine: TByteSpan; AWith: Integer);
begin
  var Loop: TByteSpan:= TByteSpan.Of_(ANode);
  var Body: TTSNode:= ANode.ChildByField(FIELD_BODY);
  var BodyFrom: Integer:= if Body.IsNull then Loop.ATo else Integer(Body.StartByte);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
  begin
    var Child: TTSNode:= ANode.NamedChild(I);
    var Inline_: TTSNode:= Child;
    if Child.NodeType = 'assignment' then Inline_:= Child.ChildByField('lhs');
    if Inline_.IsNull or (Inline_.NodeType <> NODE_INLINE_VAR) then
    begin
      Collect(Child, Loop, ARoutine, AWith, False);
      Continue;
    end;
    AddNames(Inline_, Loop, BodyFrom);
    Collect(Inline_.ChildByField(FIELD_TYPE), Loop, ARoutine, AWith, False);
    if Child.NodeType = 'assignment' then Collect(Child.ChildByField('rhs'), Loop, ARoutine, AWith, False);
  end;
end;

{ True for a function: `Result` is a variable of its own there, also when the heading of the body does not repeat the type. }
function TLocalNameMap.HasResult(const AHead: TTSNode): Boolean;
begin
  var Start: Integer:= Integer(AHead.StartByte);
  var Words: TArray<string>:= TEncoding.UTF8.GetString(FSource, Start, Min(HEAD_WORDS, Integer(AHead.EndByte) - Start)).Split([' ', #9, #10, #13, '(', ':'], TStringSplitOptions.ExcludeEmpty);
  Result:= (Words <> nil) and MatchText(Words[if (Length(Words) > 1) and SameText(Words[0], 'class') then 1 else 0], ['function', 'operator']);
end;

{ A routine or an anonymous method. The name of a nested routine belongs to the routine around it. }
procedure TLocalNameMap.CollectRoutine(const ANode: TTSNode; const ABlock, ARoutine: TByteSpan; AWith: Integer);
begin
  var Own: TByteSpan:= TByteSpan.Of_(ANode);
  var Header: TTSNode:= ANode.ChildByField('header');
  var HeadNode: TTSNode:= if Header.IsNull then ANode else Header;
  var Args: TTSNode:= HeadNode.ChildByField(FIELD_ARGS);
  var ResultType: TTSNode:= HeadNode.ChildByField(FIELD_TYPE);
  var HeadEnd: Integer:= Own.AFrom;
  if not Header.IsNull then HeadEnd:= Integer(Header.EndByte)
  else if not ResultType.IsNull then HeadEnd:= Integer(ResultType.EndByte)
  else if not Args.IsNull then HeadEnd:= Integer(Args.EndByte);
  if not Header.IsNull and IsOther(ANode, FRoot) then
  begin
    var NameNode: TTSNode:= Header.ChildByField(FIELD_NAME);
    if not NameNode.IsNull then AddDeclaration(NameNode, ARoutine, Integer(NameNode.EndByte));
  end;
  if SameText(FName, NAME_RESULT) and HasResult(HeadNode) then Declare(Own, HeadEnd);
  CollectArgs(Args, Own, ABlock, ARoutine, HeadEnd, AWith, True);
  Collect(ResultType, ABlock, ARoutine, AWith, False);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    if Integer(ANode.NamedChild(I).StartByte) >= HeadEnd then Collect(ANode.NamedChild(I), Own, Own, AWith, False);
end;

{ `Name<T>`: no local is generic, so the name is another symbol; the arguments are read. }
procedure TLocalNameMap.CollectGeneric(const ANode: TTSNode; const ABlock, ARoutine: TByteSpan; AWith: Integer; AInClass: Boolean);
begin
  var Entity: TTSNode:= ANode.ChildByField('entity');
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
  begin
    var IsTheName: Boolean:= not Entity.IsNull and (Entity.NodeType = NODE_IDENTIFIER) and (ANode.NamedChild(I) = Entity);
    if not IsTheName then Collect(ANode.NamedChild(I), ABlock, ARoutine, AWith, AInClass);
  end;
end;

{ `on E: EError do`: E is known in the statement behind `do`. }
procedure TLocalNameMap.CollectHandler(const ANode: TTSNode; const ARoutine: TByteSpan; AWith: Integer);
begin
  var Handler: TByteSpan:= TByteSpan.Of_(ANode);
  var Variable: TTSNode:= ANode.ChildByField('variable');
  var Body: TTSNode:= ANode.ChildByField(FIELD_BODY);
  if not Variable.IsNull then AddDeclaration(Variable, Handler, if Body.IsNull then Handler.ATo else Integer(Body.StartByte));
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    if Variable.IsNull or (ANode.NamedChild(I).StartByte >= Variable.EndByte) then Collect(ANode.NamedChild(I), Handler, ARoutine, AWith, False);
end;

{ An assignment; `var X:= Value` declares X behind it. }
procedure TLocalNameMap.CollectAssignment(const ANode: TTSNode; const ABlock, ARoutine: TByteSpan; AWith: Integer; AInClass: Boolean);
begin
  var Left: TTSNode:= ANode.ChildByField('lhs');
  if Left.IsNull or (Left.NodeType <> NODE_INLINE_VAR) then
  begin
    CollectChildren(ANode, ABlock, ARoutine, AWith, AInClass);
    Exit;
  end;
  AddNames(Left, ABlock, Integer(ANode.EndByte));
  Collect(Left.ChildByField(FIELD_TYPE), ABlock, ARoutine, AWith, False);
  Collect(ANode.ChildByField('rhs'), ABlock, ARoutine, AWith, False);
end;

procedure TLocalNameMap.Collect(const ANode: TTSNode; const ABlock, ARoutine: TByteSpan; AWith: Integer; AInClass: Boolean);
begin
  if ANode.IsNull then Exit;
  var Kind: string:= ANode.NodeType;
  if Kind = NODE_IDENTIFIER then
  begin
    if not IsName(ANode) then Exit;
    var Place: TLocalOccurrence;
    Place.Node:= ANode;
    Place.Scope:= -1;
    Place.InWith:= AWith > 0;
    FOccurrences.Add(Place);
  end
  else if (Kind = NODE_ROUTINE) or (Kind = 'lambda') then CollectRoutine(ANode, ABlock, ARoutine, AWith)
  else if MatchStr(Kind, DECLARATION_NODES) then CollectDeclaration(ANode, ABlock, ARoutine, AWith, AInClass)
  else if (Kind = 'for') or (Kind = 'foreach') then CollectLoop(ANode, ARoutine, AWith)
  else if MatchStr(Kind, BLOCK_NODES) then CollectChildren(ANode, TByteSpan.Of_(ANode), ARoutine, AWith, False)
  else if (Kind = 'declClass') or (Kind = 'declIntf') or (Kind = 'declHelper') then CollectChildren(ANode, ABlock, ARoutine, AWith, True)
  else if Kind = 'asmBody' then FAsm.Add(TByteSpan.Of_(ANode))
  else if MatchStr(Kind, ['exprDot', 'genericDot', 'typerefDot']) then Collect(ANode.ChildByField('lhs'), ABlock, ARoutine, AWith, AInClass) { the right side is a member }
  else if MatchStr(Kind, GENERIC_NODES) then CollectGeneric(ANode, ABlock, ARoutine, AWith, AInClass)
  else if Kind = 'inherited' then Exit { the name behind it is a member of the ancestor }
  else if Kind = 'with' then
  begin
    FWith.Add(TByteSpan.Of_(ANode));
    var First: TTSNode:= ANode.ChildByField('entity');
    for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
      Collect(ANode.NamedChild(I), ABlock, ARoutine, if not First.IsNull and (ANode.NamedChild(I) = First) then AWith else AWith + 1, False);
  end
  else if Kind = 'exceptionHandler' then CollectHandler(ANode, ARoutine, AWith)
  else if Kind = 'assignment' then CollectAssignment(ANode, ABlock, ARoutine, AWith, AInClass)
  else CollectChildren(ANode, ABlock, ARoutine, AWith, AInClass);
end;

function TLocalNameMap.ScopeAt(AByte: Integer): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to FScopes.Count - 1 do
  begin
    var Decl: TLocalDeclaration:= FScopes[I];
    if not Decl.Scope.Holds(AByte) or (AByte < Decl.VisibleFrom) then Continue;
    if (Result < 0) or (Decl.Scope.ATo - Decl.Scope.AFrom < FScopes[Result].Scope.ATo - FScopes[Result].Scope.AFrom) then Result:= I;
  end;
end;

function TLocalNameMap.ScopeAround(AByte: Integer): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to FScopes.Count - 1 do
  begin
    var Span: TByteSpan:= FScopes[I].Scope;
    if Span.Holds(AByte) and ((Result < 0) or (Span.ATo - Span.AFrom < FScopes[Result].Scope.ATo - FScopes[Result].Scope.AFrom)) then Result:= I;
  end;
end;

function TLocalNameMap.SpanOf(AIndex: Integer): TByteSpan;
begin
  Result:= FScopes[AIndex].Scope;
end;

function TLocalNameMap.InAsm(AByte: Integer): Boolean;
begin
  Result:= False;
  for var Span: TByteSpan in FAsm do Result:= Result or Span.Holds(AByte);
end;

function TLocalNameMap.InWith(AByte: Integer): Boolean;
begin
  Result:= False;
  for var Span: TByteSpan in FWith do Result:= Result or Span.Holds(AByte);
end;

function TLocalNameMap.HasAsm: Boolean;
begin
  Result:= FAsm.Count > 0;
end;

end.