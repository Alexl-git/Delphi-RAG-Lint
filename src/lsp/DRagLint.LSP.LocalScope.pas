unit DRagLint.LSP.LocalScope;

{ 2.13 LSP313: the names a position in a routine sees without the index: parameters, `var` / `const` sections, inline variables,
  loop and exception variables and nested routines. Read from the syntax tree of the text the editor shows, so an unsaved
  line counts and a block's own variable is told from one of the same name in another block. }

interface

uses
  System.SysUtils
  , TreeSitter
  , DRagLint.Core.Model
  ;

type
  /// <summary>One name declared inside a routine.</summary>
  TLocalName = record
    /// <summary>The name as declared.</summary>
    Name    : string     ;
    /// <summary>The declared type as written; '' for an inferred one and for a routine.</summary>
    TypeText: string     ;
    /// <summary>skParam, skLocalVar, skConstDecl or skProcedure (a nested routine).</summary>
    Kind    : TSymbolKind;
    /// <summary>The identifier of the declaration.</summary>
    Node    : TTSNode    ;
    /// <summary>The declaration is outside a `with` that holds the position: a member of the `with` object of the same name hides it.</summary>
    BehindWith: Boolean  ;
  end;

  /// <summary>Reads the local names of a position from a syntax tree.</summary>
  /// <remarks>Stateless. The nodes belong to the tree the caller passed and die with it.</remarks>
  TLocalScope = class
  public
    /// <summary>The names visible at a position, nearest scope first.</summary>
    /// <param name="ARoot">Root node of the file's tree.</param>
    /// <param name="ASource">The UTF-8 bytes the tree was read from.</param>
    /// <param name="ALine0">0-based line.</param>
    /// <param name="AByteCol0">0-based byte column.</param>
    /// <param name="AOwner">The type whose method holds the position, as its heading writes it; '' for a plain routine.</param>
    /// <returns>Empty outside a routine body and the main block of a program.</returns>
    /// <remarks>An inline variable counts from the statement after its declaration to the end of its block.</remarks>
    class function VisibleAt(const ARoot: TTSNode; const ASource: TBytes; ALine0, AByteCol0: Integer; out AOwner: string): TArray<TLocalName>; static;
    /// <summary>The declaration the identifier at a position means, when it is certainly a parameter, a variable or a constant of the routine around it.</summary>
    /// <param name="ARoot">Root node of the file's tree.</param>
    /// <param name="ASource">The UTF-8 bytes the tree was read from.</param>
    /// <param name="ALine0">0-based line.</param>
    /// <param name="AByteCol0">0-based byte column.</param>
    /// <param name="ADecl">The declaration; undefined when the result is False.</param>
    /// <returns>False for a member after a dot, a name that is not local, and a local name inside a `with` that may hide it.</returns>
    class function DeclarationAt(const ARoot: TTSNode; const ASource: TBytes; ALine0, AByteCol0: Integer; out ADecl: TLocalName): Boolean; static;
  end;

implementation

uses
  System.StrUtils
  , DRagLint.Core.DelphiName
  ;

const
  N_IDENT  = 'identifier';
  N_LAMBDA = 'lambda';
  N_DEF    = 'defProc';
  { the nodes whose children are statements that follow one another }
  STATEMENT_LISTS: array[0..3] of string = ('block', 'statements', 'exceptionElse', 'case');
  { a parent under which an identifier is no use of a variable }
  NO_VALUE_PARENTS: array[0..3] of string = ('typeref', 'inherited', 'goto', 'label');

{ True when the place is before the point. }
function IsBefore(ALine, ACol: Integer; const APoint: TTSPoint): Boolean;
begin
  Result:= if ALine = Integer(APoint.row) then ACol < Integer(APoint.column) else ALine < Integer(APoint.row);
end;

function Holds(const ANode: TTSNode; ALine, ACol: Integer): Boolean;
begin
  Result:= not IsBefore(ALine, ACol, ANode.StartPoint) and IsBefore(ALine, ACol, ANode.EndPoint);
end;

function LeafAt(const ARoot: TTSNode; ALine, ACol: Integer): TTSNode;
begin
  Result:= ARoot;
  if Result.IsNull then Exit;
  var Deeper: Boolean;
  repeat
    Deeper:= False;
    for var I: Integer:= 0 to Result.NamedChildCount - 1 do
    begin
      var Child: TTSNode:= Result.NamedChild(I);
      if not Holds(Child, ALine, ACol) then Continue;
      Result:= Child;
      Deeper:= True;
      Break;
    end;
  until not Deeper;
end;

function SameNode(const A, B: TTSNode): Boolean;
begin
  Result:= not A.IsNull and not B.IsNull and (A.StartByte = B.StartByte) and (A.EndByte = B.EndByte) and (A.NodeType = B.NodeType);
end;

function TextOf(const ANode: TTSNode; const ASource: TBytes): string;
begin
  Result:= '';
  if ANode.IsNull or (Integer(ANode.EndByte) > Length(ASource)) then Exit;
  Result:= Trim(TEncoding.UTF8.GetString(ASource, Integer(ANode.StartByte), Integer(ANode.EndByte) - Integer(ANode.StartByte)));
end;

{ The inline declaration a statement is; a null node when it is none. }
function InlineDeclOf(const AStatement: TTSNode): TTSNode;
begin
  Result:= AStatement;
  while not Result.IsNull and MatchStr(Result.NodeType, ['statement', 'assignment']) do
    Result:= if Result.NamedChildCount > 0 then Result.NamedChild(0) else Default(TTSNode);
  if not Result.IsNull and not MatchStr(Result.NodeType, ['varDef', 'varAssignDef', 'constInline']) then Result:= Default(TTSNode);
end;

{ An identifier of a declaration that stands before its type: `X: Integer absolute Y` declares X alone. }
function IsDeclaredName(const AIdent, ADecl: TTSNode): Boolean;
begin
  var TypeNode: TTSNode:= ADecl.ChildByField('type');
  Result:= (AIdent.NodeType = N_IDENT) and (TypeNode.IsNull or (AIdent.StartByte < TypeNode.StartByte));
end;

type
  { Collects while climbing from a node to the outermost routine around it. }
  TClimb = record
  strict private
    FSource: TBytes;
    FBehindWith: Boolean;
    procedure Add(const AIdent: TTSNode; const ATypeText: string; AKind: TSymbolKind);
    procedure AddDecl(const ADecl: TTSNode; AKind: TSymbolKind);
    procedure AddList(const AParent, AFrom: TTSNode);
    procedure AddRoutine(const ARoutine, AFrom: TTSNode);
    procedure AddOf(const AParent, AFrom: TTSNode);
  public
    Names: TArray<TLocalName>;
    Owner: string;
    procedure Run(const ANode: TTSNode; const ASource: TBytes);
  end;

procedure TClimb.Add(const AIdent: TTSNode; const ATypeText: string; AKind: TSymbolKind);
var
  Item: TLocalName;
begin
  Item.Name      := WithoutNameEscape(TextOf(AIdent, FSource));
  Item.TypeText  := ATypeText;
  Item.Kind      := AKind;
  Item.Node      := AIdent;
  Item.BehindWith:= FBehindWith;
  if Item.Name <> '' then Names:= Names + [Item];
end;

{ Every name of one declaration: `A, B: Integer` has two. }
procedure TClimb.AddDecl(const ADecl: TTSNode; AKind: TSymbolKind);
begin
  var TypeText: string:= TextOf(ADecl.ChildByField('type'), FSource);
  for var I: Integer:= 0 to ADecl.NamedChildCount - 1 do
    if IsDeclaredName(ADecl.NamedChild(I), ADecl) then
    begin
      Add(ADecl.NamedChild(I), TypeText, AKind);
      { the identifiers after the name of a constant belong to its value }
      if AKind = skConstDecl then Exit;
    end;
end;

{ The inline declarations of AParent's statements before AFrom, the last one first. }
procedure TClimb.AddList(const AParent, AFrom: TTSNode);
begin
  for var I: Integer:= AParent.NamedChildCount - 1 downto 0 do
  begin
    if AParent.NamedChild(I).StartByte >= AFrom.StartByte then Continue;
    var Decl: TTSNode:= InlineDeclOf(AParent.NamedChild(I));
    if not Decl.IsNull then AddDecl(Decl, if Decl.NodeType = 'constInline' then skConstDecl else skLocalVar);
  end;
end;

{ Sections and parameters of a routine or an anonymous method. A nested routine sees only what is declared before it. }
procedure TClimb.AddRoutine(const ARoutine, AFrom: TTSNode);
begin
  var Heading: TTSNode:= if ARoutine.NodeType = N_DEF then ARoutine.ChildByField('header') else ARoutine;
  if SameNode(Heading, AFrom) then Exit;
  for var I: Integer:= ARoutine.NamedChildCount - 1 downto 0 do
  begin
    var Part: TTSNode:= ARoutine.NamedChild(I);
    if Part.StartByte > AFrom.StartByte then Continue;
    if MatchStr(Part.NodeType, ['declVars', 'declConsts']) then
      for var J: Integer:= Part.NamedChildCount - 1 downto 0 do
      begin
        if Part.NamedChild(J).NodeType = 'declVar' then AddDecl(Part.NamedChild(J), skLocalVar)
        else if Part.NamedChild(J).NodeType = 'declConst' then AddDecl(Part.NamedChild(J), skConstDecl);
      end
    else if Part.NodeType = N_DEF then
    begin
      var Header: TTSNode:= Part.ChildByField('header');
      if not Header.IsNull then Add(Header.ChildByField('name'), '', skProcedure);
    end;
  end;
  if Heading.IsNull then Exit;
  var Args: TTSNode:= Heading.ChildByField('args');
  if not Args.IsNull then
    for var I: Integer:= 0 to Args.NamedChildCount - 1 do
      if Args.NamedChild(I).NodeType = 'declArg' then AddDecl(Args.NamedChild(I), skParam);
end;

procedure TClimb.AddOf(const AParent, AFrom: TTSNode);
begin
  var Kind: string:= AParent.NodeType;
  if MatchStr(Kind, STATEMENT_LISTS) then AddList(AParent, AFrom)
  else if MatchStr(Kind, ['for', 'foreach']) then
  begin
    if not SameNode(AParent.ChildByField('body'), AFrom) then Exit;
    var Decl: TTSNode:= InlineDeclOf(AParent.ChildByField(if Kind = 'for' then 'start' else 'iterator'));
    if not Decl.IsNull then AddDecl(Decl, skLocalVar);
  end
  else if Kind = 'exceptionHandler' then
  begin
    var Name: TTSNode:= AParent.ChildByField('variable');
    if not Name.IsNull and SameNode(AParent.ChildByField('body'), AFrom) then Add(Name, TextOf(AParent.ChildByField('exception'), FSource), skLocalVar);
  end
  else if Kind = 'with' then
  begin
    { the first object is outside; a second one already sees the first }
    if not SameNode(AParent.ChildByField('entity'), AFrom) then FBehindWith:= True;
  end
  else if MatchStr(Kind, [N_DEF, N_LAMBDA]) then AddRoutine(AParent, AFrom);
end;

procedure TClimb.Run(const ANode: TTSNode; const ASource: TBytes);
begin
  Names      := nil;
  Owner      := '';
  FSource    := ASource;
  FBehindWith:= False;
  var From  : TTSNode:= ANode;
  var Parent: TTSNode:= ANode.Parent;
  var Method: TTSNode:= if ANode.NodeType = N_DEF then ANode else Default(TTSNode);
  while not Parent.IsNull do
  begin
    AddOf(Parent, From);
    if Parent.NodeType = N_DEF then Method:= Parent;
    From  := Parent;
    Parent:= Parent.Parent;
  end;
  if Method.IsNull then Exit;
  var Header: TTSNode:= Method.ChildByField('header');
  if Header.IsNull then Exit;
  var Name: string:= TextOf(Header.ChildByField('name'), ASource);
  if LastDelimiter('.', Name) > 0 then Owner:= Copy(Name, 1, LastDelimiter('.', Name) - 1);
end;

{ Is ANode the name in its own declaration inside a routine (or a parameter of any heading)? Kind and type of the declaration in ADecl. }
function IsOwnDeclaration(const ANode: TTSNode; const ASource: TBytes; out ADecl: TLocalName): Boolean;
begin
  Result:= False;
  ADecl:= Default(TLocalName);
  var Parent: TTSNode:= ANode.Parent;
  if Parent.IsNull then Exit;
  var Kind: string:= Parent.NodeType;
  if Kind = 'exceptionHandler' then Result:= SameNode(Parent.ChildByField('variable'), ANode)
  else if MatchStr(Kind, ['constInline', 'declConst']) then Result:= SameNode(Parent.ChildByField('name'), ANode)
  else Result:= MatchStr(Kind, ['varDef', 'varAssignDef', 'declVar', 'declArg']) and IsDeclaredName(ANode, Parent);
  if not Result then Exit;
  if MatchStr(Kind, ['declVar', 'declConst']) then
  begin
    { of a routine's section, not of the unit or of a class inside }
    var Section: TTSNode:= Parent.Parent;
    if Section.IsNull or Section.Parent.IsNull or not MatchStr(Section.Parent.NodeType, [N_DEF, N_LAMBDA]) then Exit(False);
  end;
  ADecl.Name    := WithoutNameEscape(TextOf(ANode, ASource));
  ADecl.TypeText:= TextOf(Parent.ChildByField(if Kind = 'exceptionHandler' then 'exception' else 'type'), ASource);
  ADecl.Kind    := if Kind = 'declArg' then skParam else if MatchStr(Kind, ['constInline', 'declConst']) then skConstDecl else skLocalVar;
  ADecl.Node    := ANode;
end;

class function TLocalScope.VisibleAt(const ARoot: TTSNode; const ASource: TBytes; ALine0, AByteCol0: Integer; out AOwner: string): TArray<TLocalName>;
var
  Climb: TClimb;
begin
  Result:= nil;
  AOwner:= '';
  var Leaf: TTSNode:= LeafAt(ARoot, ALine0, AByteCol0);
  if Leaf.IsNull then Exit;
  Climb.Run(Leaf, ASource);
  Result:= Climb.Names;
  AOwner:= Climb.Owner;
end;

{ False for a word that names no variable where it stands: a type, a label, a member after a dot, a field of a record constant. }
function MayNameLocal(const ALeaf: TTSNode): Boolean;
begin
  Result:= False;
  var Parent: TTSNode:= ALeaf.Parent;
  if Parent.IsNull or MatchStr(Parent.NodeType, NO_VALUE_PARENTS) then Exit;
  if MatchStr(Parent.NodeType, ['exprDot', 'genericDot']) then Exit(SameNode(Parent.ChildByField('lhs'), ALeaf));
  Result:= (Parent.NodeType <> 'recInitializerField') or not SameNode(Parent.ChildByField('name'), ALeaf);
end;

class function TLocalScope.DeclarationAt(const ARoot: TTSNode; const ASource: TBytes; ALine0, AByteCol0: Integer; out ADecl: TLocalName): Boolean;
var
  Climb: TClimb;
begin
  Result:= False;
  ADecl:= Default(TLocalName);
  var Leaf: TTSNode:= LeafAt(ARoot, ALine0, AByteCol0);
  if Leaf.IsNull or (Leaf.NodeType <> N_IDENT) then Exit;
  if IsOwnDeclaration(Leaf, ASource, ADecl) then Exit(True);
  if not MayNameLocal(Leaf) then Exit;
  var Wanted: string:= WithoutNameEscape(TextOf(Leaf, ASource));
  Climb.Run(Leaf, ASource);
  for var Item: TLocalName in Climb.Names do
    if SameText(Item.Name, Wanted) then
    begin
      ADecl:= Item;
      Exit(not Item.BehindWith and (Item.Kind <> skProcedure));
    end;
end;

end.
