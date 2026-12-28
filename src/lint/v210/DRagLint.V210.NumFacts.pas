unit DRagLint.V210.NumFacts;

{ 2.1 number rules, shared part: what ONE unit says about numbers -- the value of a constant expression, the declared type of a
  name, the routine a call names, the state of the overflow-check directive at a position, and the constant a local holds on
  every path to a call. Reads the parse tree; the project index (optional) adds the types of fields and of unit variables and
  the routines of other units that hide an RTL name. No extractor fact. Used only by DRagLint.V210.NumRules. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Interfaces
  , DRagLint.Analysis.Flow.Lattices
  , DRagLint.V169.RcH1
  ;

type
  /// <summary>The value of a constant numeric expression.</summary>
  /// <remarks>
  /// Num always holds the value; Int only when IsInt.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V210.NumFacts.TNumConstFlow.Apply (DRagLint.V210.NumFacts.pas), DRagLint.V210.NumFacts.TNumUnit.Eval (DRagLint.V210.NumFacts.pas), DRagLint.V210.NumFacts.TNumUnit.EvalBinary (DRagLint.V210.NumFacts.pas), DRagLint.V210.NumFacts.TNumUnit.EvalBinary.Divide (DRagLint.V210.NumFacts.pas), DRagLint.V210.NumFacts.TNumUnit.EvalBound (DRagLint.V210.NumFacts.pas) (+15 more)</para>
  /// <para>Used in units: DRagLint.V210.NumFacts, DRagLint.V210.NumRules</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TNumValue = record
    IsInt: Boolean;
    Int  : Int64;
    Num  : Double;
    /// <summary>An integer value.</summary>
    /// <param name="AValue">The value.</param>
    /// <returns>The record with IsInt set.</returns>
    class function OfInt(AValue: Int64): TNumValue; static;
    /// <summary>A floating-point value.</summary>
    /// <param name="AValue">The value.</param>
    /// <returns>The record with IsInt clear.</returns>
    class function OfNum(AValue: Double): TNumValue; static;
    /// <summary>The value as the code would write it, for a message.</summary>
    /// <returns>Decimal text, independent of the locale.</returns>
    function Show: string;
  end;

  /// <summary>What is known about one local at a program point.</summary>
  TNumCellKind = (nckUnreached, nckConst, nckAny);

  /// <summary>One local at a program point: its value when Kind is nckConst.</summary>
  TNumCell = record
    Kind : TNumCellKind;
    Value: TNumValue;
  end;

  /// <summary>The locals of a routine at a program point.</summary>
  /// <remarks>
  /// Vars nil: no knowledge of locals. Vars is not owned.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V210.NumFacts.TNumUnit.EvalName (DRagLint.V210.NumFacts.pas), DRagLint.V210.NumRules.TNumScan.LimitIsSafe (DRagLint.V210.NumRules.pas), DRagLint.V210.NumRules.TNumScan.LimitIsSafe.LastStart (DRagLint.V210.NumRules.pas), DRagLint.V210.NumRules.TNumScan.StepOf (DRagLint.V210.NumRules.pas), DRagLint.V210.NumRules.TNumScan.Walk (DRagLint.V210.NumRules.pas) (+14 more)</para>
  /// <para>Used in units: DRagLint.V210.NumFacts, DRagLint.V210.NumRules</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TNumState = record
    Vars : TRoutineVarTable;
    Cells: TArray<TNumCell>;
  end;

  /// <summary>State of the overflow-check directive at a source position, as the unit itself writes it.</summary>
  TOverflowChecks = (ocUnknown, ocOn, ocOff);

  /// <summary>Size and sign of an integer type; Bits 0 = not a known integer type, NATIVE_BITS = follows the platform.</summary>
  TIntShape = record
    Bits  : Integer;
    Signed: Boolean;
  end;

  /// <summary>Number facts of one parsed unit.</summary>
  /// <remarks>
  /// Not thread-safe. Does not own the source, the tree or the store; must not outlive them.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V210.NumFacts.NumFlowFilter (DRagLint.V210.NumFacts.pas), DRagLint.V210.NumFacts.TNumConstFlow.Apply (DRagLint.V210.NumFacts.pas), DRagLint.V210.NumRules.TNumScan.CheckCall (DRagLint.V210.NumRules.pas), DRagLint.V210.NumRules.TNumScan.CheckFloatLoop.Search (DRagLint.V210.NumRules.pas), DRagLint.V210.NumRules.TNumScan.CheckFloatLoop.Try1 (DRagLint.V210.NumRules.pas) (+23 more)</para>
  /// <para>Used in units: DRagLint.V210.NumFacts, DRagLint.V210.NumRules, DRagLint.V290.TickCount, DRagLint.V311.ResultTests</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TNumUnit = class  // dl:ok high-response@185d -- REVIEWED 2026-12-20 RULENUM: one facade over the facts of a unit; its callers see eleven questions
  public const
    /// <summary>TIntShape.Bits of NativeInt / NativeUInt.</summary>
    NATIVE_BITS = -1;
  strict private
    FPath    : string;
    FSrc     : TBytes;
    FRoot    : TTSNode;
    FStore   : ISymbolStore;
    FText    : string;
    FConsts  : TDictionary<string, TTSNode>;
    FDeclared: TDictionary<string, Boolean>;
    FForeign : TDictionary<string, Boolean>;
    FTables  : TObjectDictionary<Integer, TRoutineVarTable>;
    FScope   : TRcH1Scope;
    FDepth   : Integer;
    procedure NeedNames;
    function HiddenByProject(const AName: string): Boolean;
    procedure CollectNames(const ANode: TTSNode);
    function EvalName(const ANode: TTSNode; const AState: TNumState; out AValue: TNumValue): Boolean;
    function EvalBinary(const ANode: TTSNode; const AState: TNumState; out AValue: TNumValue): Boolean;
    function EvalBound(const ACall: TTSNode; out AValue: TNumValue): Boolean;
    function EvalNumber(const ANode: TTSNode; out AValue: TNumValue): Boolean;
    function EvalSigned(const ANode: TTSNode; const AState: TNumState; out AValue: TNumValue): Boolean;
  public
    /// <summary>Prepares the facts of one unit; nothing is read until a question needs it.</summary>
    /// <param name="APath">File name, for the index lookups.</param>
    /// <param name="ASrc">The bytes the tree was parsed from.</param>
    /// <param name="ARoot">Root node of the tree.</param>
    /// <param name="AStore">The project index, or nil.</param>
    constructor Create(const APath: string; const ASrc: TBytes; const ARoot: TTSNode; const AStore: ISymbolStore);
    /// <summary>Frees the caches.</summary>
    destructor Destroy; override;
    /// <summary>Lower-cased source, one character per source byte.</summary>
    /// <param name="ASrc">The bytes of the unit.</param>
    /// <returns>Text whose index 1 is byte 0, so node offsets apply to it.</returns>
    class function TextOf(const ASrc: TBytes): string; static;
    /// <summary>The node without enclosing parentheses.</summary>
    /// <param name="ANode">Any node; may be null.</param>
    /// <returns>The inner node.</returns>
    class function Unwrap(const ANode: TTSNode): TTSNode; static;
    /// <summary>The argument nodes of a call.</summary>
    /// <param name="ACall">An exprCall node.</param>
    /// <returns>The arguments in order; nil when there are none.</returns>
    class function ArgsOf(const ACall: TTSNode): TArray<TTSNode>; static;
    /// <summary>The node type of the operator of a unary or binary expression.</summary>
    /// <param name="ANode">The expression.</param>
    /// <returns>For example kAdd; '' when there is no operator.</returns>
    class function OperatorOf(const ANode: TTSNode): string; static;
    /// <summary>The innermost routine or anonymous method around a node.</summary>
    /// <param name="ANode">Any node.</param>
    /// <returns>A defProc or lambda node; null outside every routine.</returns>
    class function RoutineOf(const ANode: TTSNode): TTSNode; static;
    /// <summary>True when the type name is a floating-point type (TDateTime included).</summary>
    /// <param name="AType">Type text as declared.</param>
    /// <returns>False for an unknown type.</returns>
    class function IsFloatType(const AType: string): Boolean; static;
    /// <summary>Size and sign of an integer type name.</summary>
    /// <param name="AType">Type text as declared.</param>
    /// <returns>Bits 0 for any other type.</returns>
    class function IntShapeOf(const AType: string): TIntShape; static;
    /// <summary>Lower-cased source text of a node.</summary>
    /// <param name="ANode">Any node; may be null.</param>
    /// <returns>The text; '' for a null node.</returns>
    function Txt(const ANode: TTSNode): string;
    /// <summary>The leaf name a call or a bare name refers to, when it can only be the RTL's.</summary>
    /// <param name="AEntity">An identifier, or System / Math / System.Math with a dot and an identifier.</param>
    /// <returns>Lower-cased name; '' for any other receiver, inside a with, when this unit declares the name, and when a
    /// project unit it names declares a routine, constant or enum value of that name.</returns>
    function RtlName(const AEntity: TTSNode): string;
    /// <summary>Value of a constant expression.</summary>
    /// <param name="ANode">The expression.</param>
    /// <param name="AState">The locals at this point; Default(TNumState) for none.</param>
    /// <param name="AValue">Receives the value.</param>
    /// <returns>False when any part is not constant or not understood.</returns>
    /// <remarks>
    /// Literals, + - * / div, unary minus, Low / High of an integer type, MaxInt, Pi, constants of this unit and
    /// the locals of AState. Integer arithmetic near the 64-bit limits is refused.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V210.NumFacts.TNumConstFlow.Apply (DRagLint.V210.NumFacts.pas), DRagLint.V210.NumFacts.TNumUnit.EvalBinary (DRagLint.V210.NumFacts.pas), DRagLint.V210.NumFacts.TNumUnit.EvalName (DRagLint.V210.NumFacts.pas), DRagLint.V210.NumFacts.TNumUnit.EvalSigned (DRagLint.V210.NumFacts.pas), DRagLint.V210.NumRules.TNumScan.CheckDomain (DRagLint.V210.NumRules.pas) (+5 more)</para>
    /// <para>Calls: Default, DRagLint.V210.NumFacts.TNumUnit.EvalBinary, DRagLint.V210.NumFacts.TNumUnit.EvalBound, DRagLint.V210.NumFacts.TNumUnit.EvalName, DRagLint.V210.NumFacts.TNumUnit.EvalNumber, DRagLint.V210.NumFacts.TNumUnit.EvalSigned, DRagLint.V210.NumFacts.TNumUnit.Unwrap, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Returns: False; EvalNumber(LNode, AValue); EvalName(LNode, AState, AValue); EvalBinary(LNode, AState, AValue); EvalBound(LNode, AValue); EvalSigned(LNode, AState, AValue)</para>
    /// <para>Reads: FDepth   Writes: FDepth</para>
    /// <para>Mutates: AValue (out)</para>
    /// <seealso cref="DRagLint.V210.NumFacts.TNumUnit.EvalBinary"/>
    /// <seealso cref="DRagLint.V210.NumFacts.TNumUnit.EvalBound"/>
    /// <seealso cref="DRagLint.V210.NumFacts.TNumUnit.EvalName"/>
    /// <seealso cref="DRagLint.V210.NumFacts.TNumUnit.EvalNumber"/>
    /// <seealso cref="DRagLint.V210.NumFacts.TNumUnit.EvalSigned"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Eval(const ANode: TTSNode; const AState: TNumState; out AValue: TNumValue): Boolean;
    /// <summary>Declared type of a bare name.</summary>
    /// <param name="ANode">An identifier, or Self with a dot and an identifier.</param>
    /// <returns>Type text: a local or parameter of the enclosing routines, else (with an index) a field or unit variable;
    /// '' when unknown.</returns>
    function TypeOf(const ANode: TTSNode): string;
    /// <summary>The variable table of a routine; owned by this object.</summary>
    /// <param name="ARoutine">A defProc node.</param>
    /// <returns>The table, built once per routine.</returns>
    function VarsOf(const ARoutine: TTSNode): TRoutineVarTable;
    /// <summary>The overflow-check directive in force at a node.</summary>
    /// <param name="ANode">Any node.</param>
    /// <returns>ocUnknown when no directive of the unit precedes the node: the project options decide.</returns>
    function OverflowChecksAt(const ANode: TTSNode): TOverflowChecks;
    /// <summary>True when a condition or comparison before AExpr, in the same routine, names a variable or constant AExpr uses.</summary>
    /// <param name="AExpr">The expression.</param>
    /// <returns>True: the code tests the value, so a constant found for it may belong to a path that never runs.</returns>
    function TestedBefore(const AExpr: TTSNode): Boolean;
  end;

  /// <summary>Asks for a verdict on one node at one program point.</summary>
  TNumVisit = reference to function(const ANode: TTSNode; const AState: TNumState): Boolean;

/// <summary>The nodes for which AVisit answers True wherever they are reached, each local known only when it holds the same
/// constant on every path.</summary>
/// <param name="AUnit">Facts of the unit.</param>
/// <param name="ASrc">The bytes the tree was parsed from.</param>
/// <param name="ANodes">Expressions inside routine bodies.</param>
/// <param name="AVisit">Called with each node and the locals just before the statement that holds it.</param>
/// <returns>Accepted nodes, in the order given. A routine with goto or asm gives none, nor does code inside an anonymous
/// method.</returns>
function NumFlowFilter(AUnit: TNumUnit; const ASrc: TBytes; const ANodes: TArray<TTSNode>; const AVisit: TNumVisit): TArray<TTSNode>;

implementation

uses
  System.Math
  , System.StrUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , DRagLint.Core.Model
  , DRagLint.Lint.InReach  // dl:unit DRagLint.Lint.InReach accepted -- IN_LIBRARY is the argument of its IsHiddenFrom
  , DRagLint.Analysis.Cfg
  , DRagLint.Analysis.DataFlow
  , DRagLint.V151.CMP.Support
  ;

const
  N_IDENT = 'identifier';
  N_DOT = 'exprDot';
  N_PARENS = 'exprParens';
  N_BINARY = 'exprBinary';
  N_UNARY = 'exprUnary';
  N_CALL = 'exprCall';
  N_ARGS = 'exprArgs';
  N_NUMBER = 'literalNumber';
  N_ROUTINE = 'defProc';
  N_LAMBDA = 'lambda';
  N_WITH = 'with';
  N_CONST = 'declConst';
  N_ASSIGN = 'assignment';
  F_LHS = 'lhs';
  F_RHS = 'rhs';
  F_NAME = 'name';
  OP_ADD = 'kAdd';
  OP_SUB = 'kSub';
  OP_MUL = 'kMul';
  OP_DIV = 'kDiv';
  OP_FDIV = 'kFdiv';
  NAME_LOW = 'low';
  NAME_HIGH = 'high';
  DECLARING: array[0..6] of string = ('declVar', 'declField', 'declArg', 'declProp', 'varAssignDef', 'declEnumValue', 'declType');
  ROUTINE_HEAD = 'declProc';
  RTL_UNITS: array[0..2] of string = ('system', 'math', 'system.math');
  FLOAT_TYPES: array[0..7] of string = ('double', 'single', 'extended', 'real', 'real48', 'tdatetime', 'tdate', 'ttime');
  CONDITIONAL: array[0..4] of string = ('if', 'ifElse', 'exprIf', 'while', 'repeat');
  COMPARISONS: array[0..5] of string = ('kEq', 'kNeq', 'kLt', 'kGt', 'kLte', 'kGte');
  SYSTEM_PREFIX = 'system.';
  MAX_DEPTH = 40;
  { an Int64 result whose Double value is below this cannot have overflowed }
  INT_LIMIT = 4.0e18;
  ASCII_CASE_BIT = $20;
  INT64_BITS = 64;
  RX_OVERFLOW = '\{\$[^}]*?\b(?:q[+-]|overflowchecks\s+(?:on|off))[^}]*\}';

function InList(const AText: string; const AList: array of string): Boolean;
begin
  Result:= False;
  for var S: string in AList do
    if S = AText then Exit(True);
end;

function NormType(const AType: string): string;
begin
  Result:= LowerCase(Trim(AType));
  if Result.StartsWith(SYSTEM_PREFIX) then Result:= Result.Substring(Length(SYSTEM_PREFIX));
end;

{ TNumValue }

class function TNumValue.OfInt(AValue: Int64): TNumValue;
begin
  Result.IsInt:= True;
  Result.Int:= AValue;
  Result.Num:= AValue;
end;

class function TNumValue.OfNum(AValue: Double): TNumValue;
begin
  Result.IsInt:= False;
  Result.Int:= 0;
  Result.Num:= AValue;
end;

function TNumValue.Show: string;
begin
  Result:= if IsInt then IntToStr(Int) else FloatToStr(Num, TFormatSettings.Invariant);
end;

{ TNumUnit }

constructor TNumUnit.Create(const APath: string; const ASrc: TBytes; const ARoot: TTSNode; const AStore: ISymbolStore);
begin
  inherited Create;
  FPath:= APath;
  FSrc:= ASrc;
  FRoot:= ARoot;
  FStore:= AStore;
  FTables:= TObjectDictionary<Integer, TRoutineVarTable>.Create([doOwnsValues]);
  FForeign:= TDictionary<string, Boolean>.Create;
end;

destructor TNumUnit.Destroy;
begin
  FScope.Free;
  FForeign.Free;
  FTables.Free;
  FDeclared.Free;
  FConsts.Free;
  inherited;
end;

class function TNumUnit.TextOf(const ASrc: TBytes): string;
begin
  SetLength(Result, Length(ASrc));
  for var I: Integer:= 0 to High(ASrc) do
    Result[I + 1]:= if ASrc[I] in [Ord('A')..Ord('Z')] then Char(ASrc[I] or ASCII_CASE_BIT) else Char(ASrc[I]);
end;

class function TNumUnit.Unwrap(const ANode: TTSNode): TTSNode;
begin
  Result:= ANode;
  while (not Result.IsNull) and (Result.NodeType = N_PARENS) and (Result.NamedChildCount = 1) do
    Result:= Result.NamedChild(0);
end;

class function TNumUnit.ArgsOf(const ACall: TTSNode): TArray<TTSNode>;
begin
  Result:= nil;
  var LArgs: TTSNode:= ACall.ChildByField('args');
  if LArgs.IsNull or (LArgs.NodeType <> N_ARGS) then Exit;
  for var I: Integer:= 0 to LArgs.NamedChildCount - 1 do
    Result:= Result + [LArgs.NamedChild(I)];
end;

class function TNumUnit.OperatorOf(const ANode: TTSNode): string;
begin
  var LOp: TTSNode:= ANode.ChildByField('operator');
  Result:= if LOp.IsNull then '' else LOp.NodeType;
end;

class function TNumUnit.RoutineOf(const ANode: TTSNode): TTSNode;
begin
  Result:= ANode.Parent;
  while (not Result.IsNull) and (Result.NodeType <> N_ROUTINE) and (Result.NodeType <> N_LAMBDA) do
    Result:= Result.Parent;
end;

class function TNumUnit.IsFloatType(const AType: string): Boolean;
begin
  Result:= InList(NormType(AType), FLOAT_TYPES);
end;

class function TNumUnit.IntShapeOf(const AType: string): TIntShape;
const
  { signed / unsigned pairs; SIZES holds one entry per pair }
  NAMES: array[0..15] of string = ('shortint', 'byte', 'smallint', 'word', 'integer', 'cardinal', 'longint', 'longword',
    'fixedint', 'fixeduint', 'int32', 'uint32', 'int64', 'uint64', 'nativeint', 'nativeuint');
  SIZES: array[0..7] of Integer = (8, 16, 32, 32, 32, 32, 64, NATIVE_BITS);
begin
  Result.Bits:= 0;
  Result.Signed:= False;
  var LPos: Integer:= IndexStr(NormType(AType), NAMES);
  if LPos < 0 then Exit;
  Result.Bits:= SIZES[LPos div 2];
  Result.Signed:= not Odd(LPos);
end;

function TNumUnit.Txt(const ANode: TTSNode): string;
begin
  Result:= if ANode.IsNull then '' else CmpLow(FSrc, ANode);
end;

procedure TNumUnit.CollectNames(const ANode: TTSNode);
begin
  var LKind: string:= ANode.NodeType;
  if LKind = N_CONST then
  begin
    var LName: string:= Txt(ANode.ChildByField(F_NAME));
    var LValue: TTSNode:= ANode.ChildByField('defaultValue');
    if (not FDeclared.ContainsKey(LName)) and (not LValue.IsNull) and (LValue.NamedChildCount > 0) then
      FConsts.Add(LName, LValue.NamedChild(LValue.NamedChildCount - 1))
    else
      FConsts.Remove(LName);  { a name with two meanings is never trusted }
    FDeclared.AddOrSetValue(LName, True);
  end
  else if InList(LKind, DECLARING) then
  begin
    for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
      if ANode.NamedChild(I).NodeType = N_IDENT then
      begin
        FDeclared.AddOrSetValue(Txt(ANode.NamedChild(I)), True);
        FConsts.Remove(Txt(ANode.NamedChild(I)));
      end;
  end
  else if LKind = ROUTINE_HEAD then
    FDeclared.AddOrSetValue(CmpLeaf(Txt(ANode.ChildByField(F_NAME))), True);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
    CollectNames(ANode.NamedChild(I));
end;

procedure TNumUnit.NeedNames;
begin
  if FConsts <> nil then Exit;
  FConsts:= TDictionary<string, TTSNode>.Create;
  FDeclared:= TDictionary<string, Boolean>.Create;
  CollectNames(FRoot);
end;

{ True when this unit declares a routine, constant or enum value AName, or a project unit that this unit names does in its interface. }
function TNumUnit.HiddenByProject(const AName: string): Boolean;
begin
  Result:= False;
  if FStore = nil then Exit;
  if FText = '' then FText:= TextOf(FSrc);
  for var S: TSymbol in FStore.FindSymbolsByNameOfKinds(AName, [skFunction, skProcedure, skConstDecl, skEnumValue]) do
  begin
    var LPath: string:= FStore.GetFilePath(S.FileId);
    if IsHiddenFrom(S, IN_LIBRARY) and not SameText(LPath, FPath) then Continue;
    var LUnit: string:= LowerCase(ChangeFileExt(ExtractFileName(LPath), ''));
    if (LUnit <> '') and TRegEx.IsMatch(FText, '\b' + TRegEx.Escape(LUnit) + '\b') then Exit(True);
  end;
end;

function TNumUnit.RtlName(const AEntity: TTSNode): string;
begin
  Result:= '';
  if AEntity.IsNull then Exit;
  if (AEntity.NodeType = N_DOT) and InList(Txt(AEntity.ChildByField(F_LHS)), RTL_UNITS) then
    Exit(Txt(AEntity.ChildByField(F_RHS)));
  if AEntity.NodeType <> N_IDENT then Exit;
  var LName: string:= Txt(AEntity);
  NeedNames;
  if FDeclared.ContainsKey(LName) then Exit;
  var LForeign: Boolean;
  if not FForeign.TryGetValue(LName, LForeign) then
  begin
    LForeign:= HiddenByProject(LName);
    FForeign.Add(LName, LForeign);
  end;
  var LUp: TTSNode:= AEntity.Parent;
  while not (LUp.IsNull or (LUp.NodeType = N_WITH)) do LUp:= LUp.Parent;
  { inside a with the name may be a member of its subject }
  if LUp.IsNull and not LForeign then Result:= LName;
end;

function TNumUnit.EvalBound(const ACall: TTSNode; out AValue: TNumValue): Boolean;
begin
  Result:= False;
  AValue:= Default(TNumValue);
  var LName: string:= Txt(ACall.ChildByField('entity'));
  var LArgs: TArray<TTSNode>:= ArgsOf(ACall);
  if not MatchStr(LName, [NAME_LOW, NAME_HIGH]) or (Length(LArgs) <> 1) then Exit;
  var LShape: TIntShape:= IntShapeOf(Txt(LArgs[0]));
  if LShape.Bits <= 0 then Exit;
  if LName = NAME_LOW then
    AValue:= TNumValue.OfInt(if LShape.Signed then -(Int64(1) shl (LShape.Bits - 2)) * 2 else 0)
  else if LShape.Bits = INT64_BITS then Exit
  else
    AValue:= TNumValue.OfInt((Int64(1) shl (LShape.Bits - Ord(LShape.Signed))) - 1);
  Result:= True;
end;

function TNumUnit.EvalName(const ANode: TTSNode; const AState: TNumState; out AValue: TNumValue): Boolean;
begin
  AValue:= Default(TNumValue);
  var LName: string:= Txt(ANode);
  if AState.Vars <> nil then
  begin
    var LIdx: Integer:= AState.Vars.IndexOfAt(LName, Integer(ANode.StartByte));
    if LIdx >= 0 then
    begin
      Result:= (LIdx < Length(AState.Cells)) and (AState.Cells[LIdx].Kind = nckConst);
      if Result then AValue:= AState.Cells[LIdx].Value;
      Exit;
    end;
  end;
  NeedNames;
  var LValue: TTSNode;
  if FConsts.TryGetValue(LName, LValue) then Exit(Eval(LValue, Default(TNumState), AValue));
  Result:= MatchStr(LName, ['maxint', 'pi']) and not FDeclared.ContainsKey(LName);
  if Result then AValue:= if LName = 'pi' then TNumValue.OfNum(Pi) else TNumValue.OfInt(MaxInt);
end;

function TNumUnit.EvalBinary(const ANode: TTSNode; const AState: TNumState; out AValue: TNumValue): Boolean;

  function Huge(AValue: Double): Boolean;
  begin
    Result:= Abs(AValue) > INT_LIMIT;
  end;

  { A / B or A div B; a zero divisor and Low(Int64) div -1 have no value }
  function Divide(const A, B: TNumValue; AWhole: Boolean; out AQuotient: TNumValue): Boolean;
  begin
    AQuotient:= Default(TNumValue);
    Result:= (B.Num <> 0) and not (AWhole and (Huge(A.Num) or not (A.IsInt and B.IsInt)));
    if Result then AQuotient:= if AWhole then TNumValue.OfInt(A.Int div B.Int) else TNumValue.OfNum(A.Num / B.Num);
  end;

var
  A, B: TNumValue;
  LNum: Double;
begin
  AValue:= Default(TNumValue);
  Result:= Eval(ANode.ChildByField(F_LHS), AState, A) and Eval(ANode.ChildByField(F_RHS), AState, B);
  if not Result then Exit;
  var LInt: Boolean:= A.IsInt and B.IsInt;
  var LKind: string:= OperatorOf(ANode);
  if MatchStr(LKind, [OP_DIV, OP_FDIV]) then Exit(Divide(A, B, LKind = OP_DIV, AValue));
  if LKind = OP_ADD then LNum:= A.Num + B.Num
  else if LKind = OP_SUB then LNum:= A.Num - B.Num
  else if LKind = OP_MUL then LNum:= A.Num * B.Num
  else Exit(False);
  if not LInt then
  begin
    AValue:= TNumValue.OfNum(LNum);
    Exit;
  end;
  if Huge(LNum) or Huge(A.Num) or Huge(B.Num) then Exit(False);
  if LKind = OP_ADD then AValue:= TNumValue.OfInt(A.Int + B.Int)
  else if LKind = OP_SUB then AValue:= TNumValue.OfInt(A.Int - B.Int)
  else AValue:= TNumValue.OfInt(A.Int * B.Int);
end;

function TNumUnit.EvalNumber(const ANode: TTSNode; out AValue: TNumValue): Boolean;
begin
  AValue:= Default(TNumValue);
  var LText: string:= StringReplace(Txt(ANode), '_', '', [rfReplaceAll]);
  var LInt: Int64;
  Result:= CmpIntLiteral(LText, LInt);
  if Result then
  begin
    AValue:= TNumValue.OfInt(LInt);
    Exit;
  end;
  var LNum: Double;
  Result:= TryStrToFloat(LText, LNum, TFormatSettings.Invariant);
  if Result then AValue:= TNumValue.OfNum(LNum);
end;

function TNumUnit.EvalSigned(const ANode: TTSNode; const AState: TNumState; out AValue: TNumValue): Boolean;
begin
  AValue:= Default(TNumValue);
  var LKind: string:= OperatorOf(ANode);
  Result:= MatchStr(LKind, [OP_SUB, OP_ADD]) and Eval(ANode.ChildByField('operand'), AState, AValue);
  if (not Result) or (LKind = OP_ADD) then Exit;
  if AValue.IsInt and (Abs(AValue.Num) > INT_LIMIT) then Exit(False);
  AValue:= if AValue.IsInt then TNumValue.OfInt(-AValue.Int) else TNumValue.OfNum(-AValue.Num);
end;

function TNumUnit.Eval(const ANode: TTSNode; const AState: TNumState; out AValue: TNumValue): Boolean;
begin
  Result:= False;
  AValue:= Default(TNumValue);
  var LNode: TTSNode:= Unwrap(ANode);
  if LNode.IsNull or (FDepth >= MAX_DEPTH) then Exit;
  Inc(FDepth);
  try
    var LKind: string:= LNode.NodeType;
    if LKind = N_NUMBER then Result:= EvalNumber(LNode, AValue)
    else if LKind = N_IDENT then Result:= EvalName(LNode, AState, AValue)
    else if LKind = N_BINARY then Result:= EvalBinary(LNode, AState, AValue)
    else if LKind = N_CALL then Result:= EvalBound(LNode, AValue)
    else if LKind = N_UNARY then Result:= EvalSigned(LNode, AState, AValue);
  finally
    Dec(FDepth);
  end;
end;

function TNumUnit.VarsOf(const ARoutine: TTSNode): TRoutineVarTable;
begin
  var LKey: Integer:= Integer(ARoutine.StartByte);
  if FTables.TryGetValue(LKey, Result) then Exit;
  Result:= TRoutineVarTable.Build(ARoutine, FSrc, True);
  FTables.Add(LKey, Result);
end;

function TNumUnit.TypeOf(const ANode: TTSNode): string;
begin
  Result:= '';
  var LNode: TTSNode:= Unwrap(ANode);
  if LNode.IsNull then Exit;
  var LField: Boolean:= (LNode.NodeType = N_DOT) and (Txt(LNode.ChildByField(F_LHS)) = 'self');
  if LField then LNode:= LNode.ChildByField(F_RHS);
  if LNode.NodeType <> N_IDENT then Exit;
  var LName: string:= Txt(LNode);
  var LUp: TTSNode:= RoutineOf(LNode);
  while not (LField or LUp.IsNull) do
  begin
    if LUp.NodeType = N_ROUTINE then
    begin
      var LVars: TRoutineVarTable:= VarsOf(LUp);
      var LIdx: Integer:= LVars.IndexOfAt(LName, Integer(LNode.StartByte));
      if LIdx >= 0 then Exit(LVars.Get(LIdx).TypeText);
    end;
    LUp:= RoutineOf(LUp);
  end;
  if FStore = nil then Exit;
  if FScope = nil then FScope:= TRcH1Scope.Create(FStore.FindSymbolsByFile(FPath));
  Result:= FScope.TypeAt(LName, Integer(LNode.StartPoint.Row) + 1);
end;

function TNumUnit.OverflowChecksAt(const ANode: TTSNode): TOverflowChecks;
begin
  Result:= ocUnknown;
  if FText = '' then FText:= TextOf(FSrc);
  var OnRx: TRegEx:= TRegEx.Create('\bq\+|\bon\b');
  for var M: TMatch in TRegEx.Matches(Copy(FText, 1, Integer(ANode.StartByte)), RX_OVERFLOW) do
    if not M.Value.StartsWith('{$ifopt') then
      Result:= if OnRx.IsMatch(M.Value) then ocOn else ocOff;
end;

function TNumUnit.TestedBefore(const AExpr: TTSNode): Boolean;
var
  LNames: TList<string>;
  LLimit: Integer;

  procedure Names(const ANode: TTSNode);
  begin
    if (ANode.NodeType = N_IDENT) and (IntShapeOf(Txt(ANode)).Bits = 0) and not MatchStr(Txt(ANode), [NAME_LOW, NAME_HIGH]) then
      LNames.Add(Txt(ANode));
    for var I: Integer:= 0 to ANode.NamedChildCount - 1 do Names(ANode.NamedChild(I));
  end;

  function Mentions(const ANode: TTSNode): Boolean;
  begin
    Result:= False;
    if ANode.IsNull then Exit;
    if (ANode.NodeType = N_IDENT) and LNames.Contains(Txt(ANode)) then Exit(True);
    for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
      if Mentions(ANode.NamedChild(I)) then Exit(True);
  end;

  function Tested(const ANode: TTSNode): Boolean;
  begin
    Result:= False;
    if Integer(ANode.StartByte) >= LLimit then Exit;
    var LKind: string:= ANode.NodeType;
    if InList(LKind, CONDITIONAL) and Mentions(ANode.ChildByField('condition')) then Exit(True);
    if (LKind = N_BINARY) and InList(OperatorOf(ANode), COMPARISONS) and Mentions(ANode) then Exit(True);
    if (LKind = 'case') and (ANode.NamedChildCount > 1) and Mentions(ANode.NamedChild(1)) then Exit(True);
    for var I: Integer:= 0 to ANode.NamedChildCount - 1 do
      if Tested(ANode.NamedChild(I)) then Exit(True);
  end;

begin
  Result:= False;
  var LRoutine: TTSNode:= RoutineOf(AExpr);
  if LRoutine.IsNull then Exit;
  LLimit:= Integer(AExpr.StartByte);
  LNames:= TList<string>.Create;
  try
    Names(AExpr);
    Result:= (LNames.Count > 0) and Tested(LRoutine);
  finally
    LNames.Free;
  end;
end;

{ ---------- constants of locals over the flow graph ---------- }

type
  { Must-analysis: a cell is nckConst only when the local holds that one value on every path to the point. }
  TNumConstFlow = class(TInterfacedObject, IDataFlowAnalysis<TArray<TNumCell>>)
  strict private
    FUnit : TNumUnit;
    FSrc  : TBytes;
    FVars : TRoutineVarTable;
    FLoose: TArray<Boolean>;  { never constant: captured, or the variable of a for loop }
    function Filled(AKind: TNumCellKind): TArray<TNumCell>;
  public
    constructor Create(AUnit: TNumUnit; const ASrc: TBytes; AVars: TRoutineVarTable; const ALoose: TArray<Boolean>);
    function Direction: TFlowDir;
    function Bottom: TArray<TNumCell>;
    function Boundary: TArray<TNumCell>;
    function Join(const A, B: TArray<TNumCell>): TArray<TNumCell>;
    function Transfer(const ABlock: TCfgBlock; const AIn: TArray<TNumCell>): TArray<TNumCell>;
    function Equals(const A, B: TArray<TNumCell>): Boolean; reintroduce;
    procedure BlockIn(const ABlock: TCfgBlock; var ACells: TArray<TNumCell>);
    procedure Apply(const AItem: TCfgItem; var ACells: TArray<TNumCell>);
  end;

constructor TNumConstFlow.Create(AUnit: TNumUnit; const ASrc: TBytes; AVars: TRoutineVarTable; const ALoose: TArray<Boolean>);
begin
  inherited Create;
  FUnit:= AUnit;
  FSrc:= ASrc;
  FVars:= AVars;
  FLoose:= ALoose;
end;

function TNumConstFlow.Filled(AKind: TNumCellKind): TArray<TNumCell>;
begin
  SetLength(Result, FVars.Count);
  for var I: Integer:= 0 to High(Result) do
  begin
    Result[I]:= Default(TNumCell);
    Result[I].Kind:= AKind;
  end;
end;

function TNumConstFlow.Direction: TFlowDir;
begin
  Result:= fdForward;
end;

function TNumConstFlow.Bottom: TArray<TNumCell>;
begin
  Result:= Filled(nckUnreached);
end;

function TNumConstFlow.Boundary: TArray<TNumCell>;
begin
  Result:= Filled(nckAny);
end;

function SameCell(const A, B: TNumCell): Boolean;
begin
  Result:= A.Kind = B.Kind;
  if Result and (A.Kind = nckConst) then
    Result:= (A.Value.IsInt = B.Value.IsInt) and (A.Value.Int = B.Value.Int) and SameValue(A.Value.Num, B.Value.Num);
end;

function TNumConstFlow.Join(const A, B: TArray<TNumCell>): TArray<TNumCell>;
begin
  Result:= Copy(A);
  for var I: Integer:= 0 to Min(High(A), High(B)) do
    if A[I].Kind = nckUnreached then Result[I]:= B[I]
    else if (B[I].Kind <> nckUnreached) and not SameCell(A[I], B[I]) then Result[I].Kind:= nckAny;
end;

function TNumConstFlow.Equals(const A, B: TArray<TNumCell>): Boolean;
begin
  Result:= Length(A) = Length(B);
  if not Result then Exit;
  for var I: Integer:= 0 to High(A) do
    if not SameCell(A[I], B[I]) then Exit(False);
end;

procedure TNumConstFlow.BlockIn(const ABlock: TCfgBlock; var ACells: TArray<TNumCell>);
begin
  for var LName: string in ABlock.EntryDefs do
    for var I: Integer:= 0 to High(ACells) do
      if SameText(FVars.Get(I).Name, LName) then ACells[I].Kind:= nckAny;
end;

procedure TNumConstFlow.Apply(const AItem: TCfgItem; var ACells: TArray<TNumCell>);
begin
  if AItem.Opaque then
  begin
    ACells:= Filled(nckAny);
    Exit;
  end;
  var LBefore: TNumState;
  LBefore.Vars:= FVars;
  LBefore.Cells:= Copy(ACells);
  var LReads: TList<Integer>:= TList<Integer>.Create;
  var LDefs: TList<Integer>:= TList<Integer>.Create;
  try
    CollectReadsAndCallDefs(AItem.Node, FSrc, FVars, LReads, LDefs);
    for var D: Integer in LDefs do ACells[D].Kind:= nckAny;
  finally
    LDefs.Free;
    LReads.Free;
  end;
  if AItem.Node.NodeType <> N_ASSIGN then Exit;
  var LTarget: Integer:= AssignmentTargetIndex(AItem.Node, FSrc, FVars);
  if LTarget < 0 then LTarget:= AssignmentBaseIndex(AItem.Node, FSrc, FVars)
  else
  begin
    var LValue: TNumValue;
    var LType: string:= FVars.Get(LTarget).TypeText;
    var LIsFloat: Boolean:= TNumUnit.IsFloatType(LType);
    if (not FLoose[LTarget]) and (LIsFloat or (LType = '') or (TNumUnit.IntShapeOf(LType).Bits <> 0))
       and FUnit.Eval(AItem.Node.ChildByField(F_RHS), LBefore, LValue) then
    begin
      ACells[LTarget].Kind:= nckConst;
      ACells[LTarget].Value:= if LIsFloat then TNumValue.OfNum(LValue.Num) else LValue;
      Exit;
    end;
  end;
  if LTarget >= 0 then ACells[LTarget].Kind:= nckAny;
end;

function TNumConstFlow.Transfer(const ABlock: TCfgBlock; const AIn: TArray<TNumCell>): TArray<TNumCell>;
begin
  Result:= Copy(AIn);
  BlockIn(ABlock, Result);
  for var LItem: TCfgItem in ABlock.Items do Apply(LItem, Result);
end;

function Holds(const AOuter, AInner: TTSNode): Boolean;
begin
  Result:= (AOuter.StartByte <= AInner.StartByte) and (AOuter.EndByte >= AInner.EndByte);
end;

{ One routine: AVerdict[I] becomes 1 (accepted so far) or -1 (refused) for every node of ANodes the routine's blocks hold. }
procedure FlowRoutine(AUnit: TNumUnit; const ASrc: TBytes; const ARoutine: TTSNode; const ANodes: TArray<TTSNode>;
  const AVisit: TNumVisit; var AVerdict: TArray<Integer>);
begin
  var LVars: TRoutineVarTable:= AUnit.VarsOf(ARoutine);
  if LVars.Count = 0 then Exit;
  var LCfg: TCfg:= TCfgBuilder.Build(ARoutine, ASrc);
  try
    if LCfg.Skipped then Exit;
    var LLoose: TArray<Boolean>;
    SetLength(LLoose, LVars.Count);
    for var I: Integer:= 0 to High(LLoose) do
    begin
      LLoose[I]:= LVars.Get(I).Captured;
      for var LFor: TCfgForVar in LCfg.ForVars do
        if SameText(LFor.VarName, LVars.Get(I).Name) then LLoose[I]:= True;
    end;
    var LFlow: TNumConstFlow:= TNumConstFlow.Create(AUnit, ASrc, LVars, LLoose);
    var LKeep: IDataFlowAnalysis<TArray<TNumCell>>:= LFlow;
    var LIn, LOut: TArray<TArray<TNumCell>>;
    if not TDataFlowSolver<TArray<TNumCell>>.Solve(LCfg, LKeep, LIn, LOut) then Exit;
    for var B: Integer:= 0 to LCfg.BlockCount - 1 do
    begin
      var LState: TNumState;
      LState.Vars:= LVars;
      LState.Cells:= Copy(LIn[B]);
      if LState.Cells[0].Kind = nckUnreached then Continue;
      LFlow.BlockIn(LCfg.Blocks[B], LState.Cells);
      for var LItem: TCfgItem in LCfg.Blocks[B].Items do
      begin
        for var I: Integer:= 0 to Min(High(ANodes), High(AVerdict)) do
          if (AVerdict[I] >= 0) and Holds(LItem.Node, ANodes[I]) then
            AVerdict[I]:= if (not LItem.Opaque) and AVisit(ANodes[I], LState) then 1 else -1;
        LFlow.Apply(LItem, LState.Cells);
      end;
    end;
  finally
    LCfg.Free;
  end;
end;

function NumFlowFilter(AUnit: TNumUnit; const ASrc: TBytes; const ANodes: TArray<TTSNode>; const AVisit: TNumVisit): TArray<TTSNode>;
begin
  Result:= nil;
  var LGroups: TObjectDictionary<Integer, TList<TTSNode>>:= TObjectDictionary<Integer, TList<TTSNode>>.Create([doOwnsValues]);
  var LGood: TDictionary<Integer, Boolean>:= TDictionary<Integer, Boolean>.Create;
  try
    for var LNode: TTSNode in ANodes do
    begin
      var LRoutine: TTSNode:= TNumUnit.RoutineOf(LNode);
      if LRoutine.IsNull or (LRoutine.NodeType <> N_ROUTINE) then Continue;
      var LGroup: TList<TTSNode>;
      if not LGroups.TryGetValue(Integer(LRoutine.StartByte), LGroup) then
      begin
        LGroup:= TList<TTSNode>.Create;
        LGroups.Add(Integer(LRoutine.StartByte), LGroup);
      end;
      LGroup.Add(LNode);
    end;
    for var LGroup: TList<TTSNode> in LGroups.Values do
    begin
      var LMine: TArray<TTSNode>:= LGroup.ToArray;
      var LVerdict: TArray<Integer>:= nil;
      SetLength(LVerdict, Length(LMine));
      FlowRoutine(AUnit, ASrc, TNumUnit.RoutineOf(LMine[0]), LMine, AVisit, LVerdict);
      for var I: Integer:= 0 to High(LMine) do
        if LVerdict[I] > 0 then LGood.AddOrSetValue(Integer(LMine[I].StartByte), True);
    end;
    for var LNode: TTSNode in ANodes do
      if LGood.ContainsKey(Integer(LNode.StartByte)) then Result:= Result + [LNode];
  finally
    LGood.Free;
    LGroups.Free;
  end;
end;

end.
