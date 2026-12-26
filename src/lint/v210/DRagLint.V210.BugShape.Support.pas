unit DRagLint.V210.BugShape.Support;

{ Shared reader of the 2.1 bug-shape rules: one parsed unit, its nodes by type, the declared type of a name and the
  value of a constant. Every lookup answers "unknown" instead of guessing; a rule that gets "unknown" stays silent. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  , DRagLint.Lint.RefTypeRules
  ;

const
  /// <summary>Category of every bug-shape rule.</summary>
  BUG_SHAPE_CATEGORY = 'bug-patterns';
  /// <summary>Severity of every bug-shape rule.</summary>
  BUG_SHAPE_SEVERITY = 'warning';

type
  /// <summary>One unit as the bug-shape rules read it.</summary>
  /// <remarks>
  /// Not thread-safe; lives for one CheckFile call. Must not outlive the stores of its context.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V210.ArgumentName.CheckArgumentName (DRagLint.V210.ArgumentName.pas), DRagLint.V210.BooleanEval.CastsTo (DRagLint.V210.BooleanEval.pas), DRagLint.V210.BooleanEval.CheckBooleanEval (DRagLint.V210.BooleanEval.pas), DRagLint.V210.BooleanEval.DividesBy (DRagLint.V210.BooleanEval.pas), DRagLint.V210.BooleanEval.IsComparisonGuard (DRagLint.V210.BooleanEval.pas) (+207 more)</para>
  /// <para>Used in units: DRagLint.V210.ArgumentName, DRagLint.V210.BooleanEval, DRagLint.V210.BugShapes, DRagLint.V210.CharRange, DRagLint.V210.ComString, DRagLint.V210.DanglingElse, DRagLint.V210.DataShapes, DRagLint.V210.DefaultArgument, DRagLint.V210.DocDeprecated, DRagLint.V210.DuplicateKey (+30 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TBugShapeUnit = class  // dl:ok high-response@5f6f -- REVIEWED 2026-12-20 v210 MEDBUG1: the one shared reader of the bug-shape rules; small lookup methods
  strict private
    FCtx: TV151FileCtx;
    FSrc: TBytes;
    FRoot: TTSNode;
    FNodes: TObjectDictionary<string, TList<TTSNode>>;
    FConsts: TDictionary<string, Extended>;
    FUnitTypes: TDictionary<string, string>;
    FRoutineTypes: TObjectDictionary<Cardinal, TDictionary<string, string>>;
    FReader: TExprTypeReader;
    procedure Collect(const ANode: TTSNode);
    procedure AddNames(const ADecl: TTSNode; ATypes: TDictionary<string, string>);
    procedure AddDecls(const ANode: TTSNode; ATypes: TDictionary<string, string>; AInRoutine: Boolean);
    function RoutineTypes(const ARoutine: TTSNode): TDictionary<string, string>;
    function ReturnTypeAt(const ANode: TTSNode): string;
    function UnitTypes: TDictionary<string, string>;
    function Consts: TDictionary<string, Extended>;
    function FindLocal(const AIdent: TTSNode; out AType: string): Boolean;
    function DeclaredType(const AIdent: TTSNode): string;
  public
    /// <summary>Reads the node lists of a parsed unit.</summary>
    /// <param name="ACtx">The file being linted; the stores may be nil.</param>
    /// <param name="ASrc">The bytes the tree was parsed from (UTF-8).</param>
    /// <param name="ARoot">Root node of the parse tree.</param>
    constructor Create(const ACtx: TV151FileCtx; const ASrc: TBytes; const ARoot: TTSNode);
    destructor Destroy; override;
    /// <summary>Every node of one type, in source order.</summary>
    /// <param name="AType">One of the collected node types (see COLLECTED).</param>
    /// <returns>The nodes; nil when there is none.</returns>
    function Nodes(const AType: string): TArray<TTSNode>;
    /// <summary>Source text of a node.</summary>
    /// <param name="ANode">Any node; a null node gives ''.</param>
    /// <returns>The text as written.</returns>
    function Text(const ANode: TTSNode): string;
    /// <summary>Source text of a node, lower case, blanks removed: the key two equal expressions share.</summary>
    /// <param name="ANode">Any node; a null node gives ''.</param>
    /// <returns>The normalised text.</returns>
    function Key(const ANode: TTSNode): string;
    /// <summary>The expression inside any number of parentheses.</summary>
    /// <param name="ANode">An expression node.</param>
    /// <returns>ANode itself when it is not parenthesised.</returns>
    class function Strip(const ANode: TTSNode): TTSNode; static;
    /// <summary>Node type of the operator of a binary or unary expression.</summary>
    /// <param name="ANode">The expression.</param>
    /// <returns>`kAdd`, `kEq` ..; '' when ANode has no operator.</returns>
    class function Op(const ANode: TTSNode): string; static;
    /// <summary>One argument of a call.</summary>
    /// <param name="ACall">An exprCall node.</param>
    /// <param name="AIndex">Zero-based position.</param>
    /// <returns>The argument; a null node when there is none.</returns>
    class function Arg(const ACall: TTSNode; AIndex: Integer): TTSNode; static;
    /// <summary>Number of arguments of a call.</summary>
    /// <param name="ACall">An exprCall node.</param>
    /// <returns>0 for a call without an argument list.</returns>
    class function ArgCount(const ACall: TTSNode): Integer; static;
    /// <summary>The nearest enclosing routine.</summary>
    /// <param name="ANode">Any node.</param>
    /// <returns>The defProc node; a null node outside every routine.</returns>
    class function Routine(const ANode: TTSNode): TTSNode; static;
    /// <summary>The outermost enclosing routine: the method itself for code in a nested routine.</summary>
    /// <param name="ANode">Any node.</param>
    /// <returns>The defProc node; a null node outside every routine.</returns>
    class function OuterRoutine(const ANode: TTSNode): TTSNode; static;
    /// <summary>The constructor call of `raise EFoo.Create(..)`.</summary>
    /// <param name="ARaise">A raise node.</param>
    /// <returns>The exprCall node whose entity is `EFoo.Create`; a null node for every other raise.</returns>
    class function RaisedCall(const ARaise: TTSNode): TTSNode; static;
    /// <summary>One-based source line a node starts on.</summary>
    /// <param name="ANode">Any node.</param>
    /// <returns>The line.</returns>
    class function LineOf(const ANode: TTSNode): Integer; static;
    /// <summary>The text on a node's first line that stands before it.</summary>
    /// <param name="ANode">Any node.</param>
    /// <returns>'' for a node at the start of a line.</returns>
    function TextBefore(const ANode: TTSNode): string;
    /// <summary>The text on a node's last line that stands after it.</summary>
    /// <param name="ANode">Any node.</param>
    /// <returns>'' for a node at the end of a line.</returns>
    function TextAfter(const ANode: TTSNode): string;
    /// <summary>True when a compiler directive stands inside a node.</summary>
    /// <param name="ANode">Any node.</param>
    /// <returns>Read from the file as it is on disk; the parsed text has its directives blanked.</returns>
    function HasDirective(const ANode: TTSNode): Boolean;
    /// <summary>The blanks the node's first line starts with.</summary>
    /// <param name="ANode">Any node.</param>
    /// <returns>The blanks as written; tabs stay tabs.</returns>
    function Indent(const ANode: TTSNode): string;
    /// <summary>True when the unit holds a text anywhere, comments included.</summary>
    /// <param name="AText">The text, lower case.</param>
    /// <returns>False when it does not occur in any case.</returns>
    function SourceHas(const AText: string): Boolean;
    /// <summary>Name of the class a declClass node declares, lower case, generic parameters cut off.</summary>
    /// <param name="AClass">A declClass node.</param>
    /// <returns>'' when it declares no named type.</returns>
    function ClassKey(const AClass: TTSNode): string;
    /// <summary>True when an identifier of that name occurs in or under a node.</summary>
    /// <param name="ANode">Where to look.</param>
    /// <param name="AName">The name, lower case.</param>
    /// <returns>False for a name that occurs in a literal or a comment only.</returns>
    function Mentions(const ANode: TTSNode; const AName: string): Boolean;
    /// <summary>True for a plain name that is a local variable or a parameter of an enclosing routine.</summary>
    /// <param name="ANode">The expression.</param>
    /// <returns>False for everything else.</returns>
    function IsLocalName(const ANode: TTSNode): Boolean;
    /// <summary>True for a name, plain or qualified, that is proven to be a constant, an enum value or a class.</summary>
    /// <param name="ANode">The expression.</param>
    /// <returns>False when something else in this unit or in the index has the same name.</returns>
    function IsConstantName(const ANode: TTSNode): Boolean;
    /// <summary>Type leaf of an expression, case as written in its declaration.</summary>
    /// <param name="ANode">The expression.</param>
    /// <returns>The index's answer, else the type written in this unit for a plain name; '' when unknown.</returns>
    function TypeOf(const ANode: TTSNode): string;
    /// <summary>The type text written for a parameter or local variable of the enclosing routines.</summary>
    /// <param name="AIdent">An identifier node.</param>
    /// <returns>The text as written, e.g. `array of Byte`; '' for any other name and for an inline variable without a type.</returns>
    function LocalType(const AIdent: TTSNode): string;
    /// <summary>The type text written for a name: a local first, then a variable or field of this unit.</summary>
    /// <param name="AIdent">An identifier node.</param>
    /// <returns>The text as written; '' when the name is unknown or declared with two types.</returns>
    function DeclText(const AIdent: TTSNode): string;
    /// <summary>The type text written for a parameter or local variable of the enclosing routines.</summary>
    /// <param name=
    /// <summary>True when the expression is proven to be a long string.</summary>
    /// <param name="ANode">The expression; a string literal counts.</param>
    /// <returns>False when the type is unknown.</returns>
    function IsString(const ANode: TTSNode): Boolean;
    /// <summary>True when the expression is proven to be a number.</summary>
    /// <param name="ANode">The expression.</param>
    /// <returns>False when the type is unknown.</returns>
    function IsNumber(const ANode: TTSNode): Boolean;
    /// <summary>Value of a constant number: a literal, a signed literal or a constant of this unit.</summary>
    /// <param name="ANode">The expression.</param>
    /// <param name="AValue">Out: the value; 0 when the result is False.</param>
    /// <returns>False for anything else, and for a name two constants of the unit share.</returns>
    function ConstValue(const ANode: TTSNode; out AValue: Extended): Boolean;
    /// <summary>The index-backed type reader of this unit.</summary>
    /// <returns>Owned by this object; Ready is False without an index.</returns>
    function Reader: TExprTypeReader;
    /// <summary>Builds one finding.</summary>
    /// <param name="ARule">Rule id.</param>
    /// <param name="ANode">The node the finding spans.</param>
    /// <param name="AMessage">The message.</param>
    /// <returns>The finding.</returns>
    function Finding(const ARule: string; const ANode: TTSNode; const AMessage: string): TLintFinding;
    /// <summary>The file being linted.</summary>
    property Ctx: TV151FileCtx read FCtx;
  end;

/// <summary>The first named child of one type.</summary>
/// <param name="ANode">The parent.</param>
/// <param name="AType">The node type.</param>
/// <returns>A null node when there is none.</returns>
function ShapeChild(const ANode: TTSNode; const AType: string): TTSNode;

implementation

uses
  DRagLint.Lint.InReach,
  System.StrUtils
  , System.Math
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Core.Interfaces
  , DRagLint.V151.CMP.Support
  ;

const
  COLLECTED: array[0..21] of string = ('exprBinary', 'exprCall', 'assignment', 'range', 'declClass', 'defProc', 'declConst',
    'literalString', 'if', 'ifElse', 'exprIf', 'for', 'raise', 'declType', 'declProc', 'statement', 'comment', 'declEnumValue', 'try', 'foreach', 'while', 'repeat');
  STRING_TYPES: array[0..5] of string = ('string', 'ansistring', 'unicodestring', 'rawbytestring', 'widestring', 'utf8string');
  NUMBER_TYPES: array[0..23] of string = ('integer', 'int64', 'cardinal', 'word', 'byte', 'smallint', 'shortint', 'longint',
    'longword', 'nativeint', 'nativeuint', 'uint64', 'fixedint', 'fixeduint', 'dword', 'single', 'double', 'extended', 'real',
    'currency', 'comp', 'tdatetime', 'tdate', 'ttime');
  N_IDENT = 'identifier';
  N_DOT = 'exprDot';
  N_PARENS = 'exprParens';
  N_ROUTINE = 'defProc';
  N_LITERAL_STRING = 'literalString';
  F_TYPE = 'type';
  F_OPERATOR = 'operator';
  F_ARGS = 'args';

constructor TBugShapeUnit.Create(const ACtx: TV151FileCtx; const ASrc: TBytes; const ARoot: TTSNode);
begin
  inherited Create;
  FCtx:= ACtx;
  FSrc:= ASrc;
  FRoot:= ARoot;
  FNodes:= TObjectDictionary<string, TList<TTSNode>>.Create([doOwnsValues]);
  for var LType: string in COLLECTED do FNodes.Add(LType, TList<TTSNode>.Create);
  FRoutineTypes:= TObjectDictionary<Cardinal, TDictionary<string, string>>.Create([doOwnsValues]);
  Collect(ARoot);
end;

destructor TBugShapeUnit.Destroy;
begin
  FReader.Free;
  FRoutineTypes.Free;
  FUnitTypes.Free;
  FConsts.Free;
  FNodes.Free;
  inherited Destroy;
end;

procedure TBugShapeUnit.Collect(const ANode: TTSNode);
var
  LList: TList<TTSNode>;
begin
  if ANode.IsNull then Exit;
  if FNodes.TryGetValue(ANode.NodeType, LList) then LList.Add(ANode);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do Collect(ANode.NamedChild(I));
end;

function TBugShapeUnit.Nodes(const AType: string): TArray<TTSNode>;
var
  LList: TList<TTSNode>;
begin
  Result:= if FNodes.TryGetValue(AType, LList) then LList.ToArray else nil;
end;

function TBugShapeUnit.Text(const ANode: TTSNode): string;
begin
  Result:= CmpText(FSrc, ANode);
end;

function TBugShapeUnit.Key(const ANode: TTSNode): string;
begin
  Result:= CmpLow(FSrc, ANode);
end;

class function TBugShapeUnit.Strip(const ANode: TTSNode): TTSNode;
begin
  Result:= ANode;
  while (not Result.IsNull) and (Result.NodeType = N_PARENS) and (Result.NamedChildCount = 1) do Result:= Result.NamedChild(0);
end;

class function TBugShapeUnit.Op(const ANode: TTSNode): string;
begin
  Result:= '';
  if ANode.IsNull then Exit;
  var LOp: TTSNode:= ANode.ChildByField(F_OPERATOR);
  if not LOp.IsNull then Result:= LOp.NodeType;
end;

class function TBugShapeUnit.ArgCount(const ACall: TTSNode): Integer;
begin
  var LArgs: TTSNode:= ACall.ChildByField(F_ARGS);
  Result:= if LArgs.IsNull then 0 else LArgs.NamedChildCount;
end;

class function TBugShapeUnit.Arg(const ACall: TTSNode; AIndex: Integer): TTSNode;
begin
  Result:= if AIndex < ArgCount(ACall) then ACall.ChildByField(F_ARGS).NamedChild(AIndex) else Default(TTSNode);
end;

class function TBugShapeUnit.Routine(const ANode: TTSNode): TTSNode;
begin
  Result:= ANode.Parent;
  while (not Result.IsNull) and (Result.NodeType <> N_ROUTINE) do Result:= Result.Parent;
end;

class function TBugShapeUnit.OuterRoutine(const ANode: TTSNode): TTSNode;
begin
  Result:= Routine(ANode);
  if Result.IsNull then Exit;
  var LNext: TTSNode:= Routine(Result);
  while not LNext.IsNull do
  begin
    Result:= LNext;
    LNext:= Routine(Result);
  end;
end;

class function TBugShapeUnit.RaisedCall(const ARaise: TTSNode): TTSNode;
begin
  Result:= if ARaise.NamedChildCount > 1 then ARaise.NamedChild(1) else Default(TTSNode);  // kRaise, then the expression
  if Result.IsNull then Exit;
  if (Result.NodeType <> 'exprCall') or (Result.ChildByField('entity').NodeType <> N_DOT) then Result:= Default(TTSNode);
end;

class function TBugShapeUnit.LineOf(const ANode: TTSNode): Integer;
begin
  Result:= Integer(ANode.StartPoint.row) + 1;
end;

function TBugShapeUnit.TextBefore(const ANode: TTSNode): string;
begin
  var LEnd: Integer:= Integer(ANode.StartByte);
  var LStart: Integer:= LEnd;
  while (LStart > 0) and (FSrc[LStart - 1] <> Ord(#10)) do Dec(LStart);
  Result:= TEncoding.UTF8.GetString(FSrc, LStart, LEnd - LStart);
end;

function TBugShapeUnit.TextAfter(const ANode: TTSNode): string;
begin
  var LStart: Integer:= Integer(ANode.EndByte);
  Result:= TEncoding.UTF8.GetString(FSrc, LStart, Length(FSrc) - LStart);
  var LBreak: Integer:= Result.IndexOf(#10);
  if LBreak >= 0 then Result:= Result.Substring(0, LBreak);
  Result:= Result.TrimRight;
end;

function TBugShapeUnit.HasDirective(const ANode: TTSNode): Boolean;
begin
  Result:= False;
  var LRaw: TBytes:= TAstParseCache.Get(FCtx.Path).RawSrc;
  for var I: Integer:= Integer(ANode.StartByte) + 1 to Min(Integer(ANode.EndByte), Length(LRaw)) - 1 do
    if (LRaw[I] = Ord('$')) and (LRaw[I - 1] in [Ord('{'), Ord('*')]) then Exit(True);
end;

function TBugShapeUnit.Indent(const ANode: TTSNode): string;
begin
  var LBefore: string:= TextBefore(ANode);
  Result:= Copy(LBefore, 1, Length(LBefore) - Length(LBefore.TrimLeft));
end;

function TBugShapeUnit.SourceHas(const AText: string): Boolean;
begin
  Result:= TEncoding.UTF8.GetString(FSrc).ToLower.Contains(AText);
end;

function ShapeChild(const ANode: TTSNode; const AType: string): TTSNode;
begin
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    if ANode.NamedChild(I).NodeType = AType then Exit(ANode.NamedChild(I));
  Result:= Default(TTSNode);
end;

function TBugShapeUnit.ClassKey(const AClass: TTSNode): string;
begin
  var LDecl: TTSNode:= AClass.Parent;
  while (not LDecl.IsNull) and (LDecl.NodeType <> 'declType') do LDecl:= LDecl.Parent;
  Result:= if LDecl.IsNull then '' else CmpLeaf(Key(LDecl.NamedChild(0)));
end;

function TBugShapeUnit.Mentions(const ANode: TTSNode; const AName: string): Boolean;
begin
  if ANode.NodeType = N_IDENT then Exit(Key(ANode) = AName);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    if Mentions(ANode.NamedChild(I), AName) then Exit(True);
  Result:= False;
end;

{ Adds the names of one declaration (`A, B: T`); a name declared twice with different types becomes ''. }
procedure TBugShapeUnit.AddNames(const ADecl: TTSNode; ATypes: TDictionary<string, string>);
var
  LKnown: string;
begin
  var LTypeNode: TTSNode:= ADecl.ChildByField(F_TYPE);
  var LType: string:= Text(LTypeNode).Trim;
  for var I: Integer:= 0 to ADecl.NamedChildCount - 1 do
  begin
    var LName: TTSNode:= ADecl.NamedChild(I);
    if LName.NodeType <> N_IDENT then Continue;
    if ATypes.TryGetValue(Key(LName), LKnown) and not SameText(LKnown, LType) then ATypes[Key(LName)]:= ''
    else ATypes.AddOrSetValue(Key(LName), LType);
  end;
end;

{ Walks the declarations under ANode: those of one routine without its nested routines, or those outside every routine. }
procedure TBugShapeUnit.AddDecls(const ANode: TTSNode; ATypes: TDictionary<string, string>; AInRoutine: Boolean);
begin
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
  begin
    var LChild: TTSNode:= ANode.NamedChild(I);
    var LKind: string:= LChild.NodeType;
    if LKind = N_ROUTINE then Continue;
    if MatchStr(LKind, ['declVar', 'declField']) or (AInRoutine and MatchStr(LKind, ['declArg', 'varDef', 'varAssignDef'])) then
      AddNames(LChild, ATypes);
    if (LKind <> 'declProc') or AInRoutine then AddDecls(LChild, ATypes, AInRoutine);
  end;
end;

function TBugShapeUnit.RoutineTypes(const ARoutine: TTSNode): TDictionary<string, string>;
begin
  if FRoutineTypes.TryGetValue(ARoutine.StartByte, Result) then Exit;
  Result:= TDictionary<string, string>.Create;
  FRoutineTypes.Add(ARoutine.StartByte, Result);
  AddDecls(ARoutine, Result, True);
end;

function TBugShapeUnit.UnitTypes: TDictionary<string, string>;
begin
  if FUnitTypes = nil then
  begin
    FUnitTypes:= TDictionary<string, string>.Create;
    AddDecls(FRoot, FUnitTypes, False);
  end;
  Result:= FUnitTypes;
end;

function TBugShapeUnit.FindLocal(const AIdent: TTSNode; out AType: string): Boolean;
begin
  AType:= '';
  var LName: string:= Key(AIdent);
  var LRoutine: TTSNode:= Routine(AIdent);
  while not LRoutine.IsNull do
  begin
    if RoutineTypes(LRoutine).TryGetValue(LName, AType) then Exit(True);
    LRoutine:= Routine(LRoutine);
  end;
  Result:= False;
end;

function TBugShapeUnit.LocalType(const AIdent: TTSNode): string;
begin
  FindLocal(AIdent, Result);
end;

function TBugShapeUnit.DeclText(const AIdent: TTSNode): string;
begin
  if not FindLocal(AIdent, Result) and not UnitTypes.TryGetValue(Key(AIdent), Result) then Result:= '';
end;

function TBugShapeUnit.DeclaredType(const AIdent: TTSNode): string;
begin
  Result:= CmpLeaf(DeclText(AIdent));
end;

function TBugShapeUnit.IsLocalName(const ANode: TTSNode): Boolean;
begin
  Result:= False;
  if ANode.IsNull or (ANode.NodeType <> N_IDENT) then Exit;
  var LRoutine: TTSNode:= Routine(ANode);
  while not LRoutine.IsNull do
  begin
    if RoutineTypes(LRoutine).ContainsKey(Key(ANode)) then Exit(True);
    LRoutine:= Routine(LRoutine);
  end;
end;

function TBugShapeUnit.IsConstantName(const ANode: TTSNode): Boolean;
begin
  if ANode.IsNull or not MatchStr(ANode.NodeType, [N_IDENT, N_DOT]) or IsLocalName(ANode) then Exit(False);
  var LName: string:= CmpLeaf(Key(ANode));
  if UnitTypes.ContainsKey(LName) then Exit(False);
  for var LKind: string in ['declConst', 'declEnumValue'] do
    for var LDecl: TTSNode in Nodes(LKind) do
      if Key(LDecl.NamedChild(0)) = LName then Exit(True);
  Result:= False;
  for var LStore: ISymbolStore in [FCtx.Store, FCtx.LibStore] do
    if LStore <> nil then
    begin
      var LNamed: TArray<TSymbol>:= LStore.FindSymbolsByNameAnyCase(LName);
      if LStore <> FCtx.Store then { every symbol of the library }
      else if ANode.NodeType = N_DOT then LNamed:= InReach(LStore, FCtx.FileId, LNamed)
      else LNamed:= BareInReach(LStore, FCtx.FileId, LNamed);
      for var LSym: TSymbol in LNamed do
        if LSym.Kind in [skConstDecl, skEnumValue, skClass, skInterface] then Result:= True
        else if LSym.Kind not in [skLocalVar, skParam] then Exit(False);
    end;
end;

function TBugShapeUnit.Reader: TExprTypeReader;
begin
  if FReader = nil then FReader:= TExprTypeReader.Create(FCtx.Store, FCtx.LibStore, FCtx.FileId, FSrc);
  Result:= FReader;
end;

function TBugShapeUnit.TypeOf(const ANode: TTSNode): string;
var
  LLeaf: string;
begin
  var LNode: TTSNode:= Strip(ANode);
  if LNode.IsNull then Exit('');
  if Reader.Ready and Reader.TypeLeafOf(LNode, LLeaf) then Exit(CmpLeaf(LLeaf));
  if LNode.NodeType <> N_IDENT then Exit('');
  Result:= DeclaredType(LNode);
  if (Result = '') and (Key(LNode) = 'result') then Result:= ReturnTypeAt(LNode);
end;

function TBugShapeUnit.ReturnTypeAt(const ANode: TTSNode): string;
begin
  Result:= '';
  var LRoutine: TTSNode:= Routine(ANode);
  while not LRoutine.IsNull and (Result = '') do
  begin
    var LHeader: TTSNode:= LRoutine.ChildByField('header');
    if not LHeader.IsNull then Result:= CmpLeaf(Text(LHeader.ChildByField(F_TYPE)).Trim);
    LRoutine:= Routine(LRoutine); { a nested procedure sees the Result of the function around it }
  end;
end;

function TBugShapeUnit.IsString(const ANode: TTSNode): Boolean;
begin
  var LNode: TTSNode:= Strip(ANode);
  Result:= (not LNode.IsNull) and ((LNode.NodeType = N_LITERAL_STRING) or MatchText(TypeOf(LNode), STRING_TYPES));
end;

function TBugShapeUnit.IsNumber(const ANode: TTSNode): Boolean;
begin
  Result:= MatchText(TypeOf(ANode), NUMBER_TYPES);
end;

function NumberOf(const AText: string; out AValue: Extended): Boolean;
var
  LInt: Int64;
begin
  var LText: string:= AText.Replace('_', '');
  Result:= CmpIntLiteral(LText, LInt);
  if Result then AValue:= LInt
  else Result:= TryStrToFloat(LText, AValue, TFormatSettings.Invariant);
  if not Result then AValue:= 0;
end;

function TBugShapeUnit.Consts: TDictionary<string, Extended>;
var
  LValue: Extended;
begin
  if FConsts = nil then
  begin
    FConsts:= TDictionary<string, Extended>.Create;
    var LClash: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
    try
      for var LDecl: TTSNode in Nodes('declConst') do
      begin
        var LName: string:= Key(LDecl.NamedChild(0));
        var LInit: TTSNode:= LDecl.NamedChild(LDecl.NamedChildCount - 1);
        var LNumber: Boolean:= (LInit.NodeType = 'defaultValue') and NumberOf(Key(LInit).TrimLeft(['=']), LValue);
        if (not LNumber) or FConsts.ContainsKey(LName) then LClash.AddOrSetValue(LName, True)
        else FConsts.AddOrSetValue(LName, LValue);
      end;
      for var LName: string in LClash.Keys do FConsts.Remove(LName);
    finally
      LClash.Free;
    end;
  end;
  Result:= FConsts;
end;

function TBugShapeUnit.ConstValue(const ANode: TTSNode; out AValue: Extended): Boolean;
begin
  AValue:= 0;
  var LNode: TTSNode:= Strip(ANode);
  if LNode.IsNull then Exit(False);
  if LNode.NodeType = N_IDENT then Exit((DeclaredType(LNode) = '') and Consts.TryGetValue(Key(LNode), AValue));
  Result:= ((LNode.NodeType = 'literalNumber') or (LNode.NodeType = 'exprUnary')) and NumberOf(Key(LNode), AValue);
end;

function TBugShapeUnit.Finding(const ARule: string; const ANode: TTSNode; const AMessage: string): TLintFinding;
begin
  Result:= CmpFinding(FCtx.Path, ARule, BUG_SHAPE_SEVERITY, AMessage, ANode, ANode);
end;

end.
