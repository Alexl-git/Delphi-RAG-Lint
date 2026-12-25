unit DRagLint.Lint.FixProof;

{ 2.7 CLAIMS27-B. A fix that deletes a statement or an expression keeps the program's behaviour only when the deleted
  text runs no code. The text alone cannot tell: `RowCount:= RowCount` runs a setter when RowCount is a property,
  `X:= NextId` calls a function, `G:= TGate.Create` creates an object and `M:= 5` runs a class operator. This unit answers
  from the declarations: the routine's own locals and parameters from the source, everything else from the open index.
  What neither shows is not proved, and the fixer leaves the code as it is. }

interface

uses
  System.SysUtils
  , TreeSitter
  , DRagLint.Core.Model
  ;

/// <summary>Is a self-assignment (`X:= X`) one that runs no code: every name in its target is a plain variable, a parameter or a
/// field, and every subscript reads an array?</summary>
/// <param name="AFinding">The finding; its start is the start of the assignment.</param>
/// <param name="AReason">Why the target is not proved to be plain storage; '' when it is.</param>
/// <returns>True only when proved. False for a property (its setter runs), an array or default property, a call in the index, a
/// name inside a `with` statement, a record with an Assign operator, and every name neither the source nor the index declares.</returns>
/// <remarks>A local or a parameter of the routine is proved from the source; a field or a unit variable needs the index of the
/// current --fix run (AutofixStore). A unit variable used in a method is not proved: a property of an ancestor the index does not
/// know may hide it. Reads the file through TAstParseCache.</remarks>
function SelfAssignmentIsPlain(const AFinding: TLintFinding; out AReason: string): Boolean;

/// <summary>Does the assignment ANode run no code, so that its removal can only lose the stored value?</summary>
/// <param name="AFile">The file the tree was parsed from.</param>
/// <param name="ASource">The parsed bytes of the file.</param>
/// <param name="ANode">The `assignment` node.</param>
/// <param name="AReason">What may run code, or is not known; '' when nothing does.</param>
/// <returns>True when the target is plain storage of a type that neither converts nor releases with code (no record with class
/// operators, no interface, no unknown type) and the right side runs no code.</returns>
function StoreRunsNoCode(const AFile: string; const ASource: TBytes; const ANode: TTSNode; out AReason: string): Boolean;

/// <summary>Does evaluating the expression ANode run no code: no call, no property, no class operator?</summary>
/// <param name="AFile">The file the tree was parsed from.</param>
/// <param name="ASource">The parsed bytes of the file.</param>
/// <param name="ANode">The expression node.</param>
/// <param name="AReason">What may run code, or is not known; '' when nothing does.</param>
/// <param name="ARtlCalls">True accepts the RTL functions in PURE_RTL (Length, IntToStr, a PChar cast ..) around such an expression.</param>
/// <returns>True only when proved; a name neither the source nor the index declares may be a function or a property.</returns>
function RunsNoCode(const AFile: string; const ASource: TBytes; const ANode: TTSNode; out AReason: string; ARtlCalls: Boolean = False): Boolean;

/// <summary>Is a call statement free of code besides the call itself: its receiver is plain storage, a type or a unit, and its
/// arguments run no code?</summary>
/// <param name="AFinding">The finding that starts at the call.</param>
/// <param name="AReason">What may run code, or is not known; '' when nothing does.</param>
/// <returns>True when the statement holds no argument and no receiver, or all of them are proved.</returns>
/// <remarks>Says nothing about the called routine. The RTL functions in PURE_RTL count as code-free in an argument.</remarks>
function CallPartsRunNoCode(const AFinding: TLintFinding; out AReason: string): Boolean;

/// <summary>Does `D.TryGetValue(K, V)` leave the program as `if D.ContainsKey(K) then V:= D[K]` did, also when the key is
/// missing?</summary>
/// <param name="AFinding">The finding that starts at the `if`.</param>
/// <param name="AReason">What differs, or is not known; '' when nothing does.</param>
/// <returns>True only when proved: D and K run no code, V is plain storage of the dictionary's own value type, and its old value does
/// not matter -- the statement before the `if` sets V to the default of its type, or V is a local of the routine that nobody reads
/// after the `if` before it is written again.</returns>
/// <remarks>TryGetValue sets V to the default of its type when the key is missing; the original kept the old value.</remarks>
function TryGetValueKeepsMeaning(const AFinding: TLintFinding; out AReason: string): Boolean;

implementation

uses
  System.StrUtils
  , System.RegularExpressions
  , DRagLint.Core.Interfaces
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Lint.QueryRules
  , DRagLint.Lint.Autofix
  ;

const
  { types whose store, copy and read run no user code }
  PLAIN_TYPES: array[0..51] of string = ('integer', 'cardinal', 'int64', 'uint64', 'byte', 'word', 'shortint', 'smallint', 'longint',
    'longword', 'nativeint', 'nativeuint', 'fixedint', 'fixeduint', 'int8', 'int16', 'int32', 'uint8', 'uint16', 'uint32', 'dword',
    'boolean', 'bytebool', 'wordbool', 'longbool', 'char', 'ansichar', 'widechar', 'double', 'single', 'extended', 'currency',
    'real', 'comp', 'string', 'unicodestring', 'ansistring', 'widestring', 'rawbytestring', 'utf8string', 'shortstring', 'pointer',
    'pchar', 'pansichar', 'pwidechar', 'tdatetime', 'tdate', 'ttime', 'thandle', 'hwnd', 'tobject', 'tclass');
  { RTL functions whose call is one with no effect }
  PURE_RTL: array[0..13] of string = ('pchar', 'pwidechar', 'pansichar', 'string', 'ansistring', 'integer', 'ord', 'chr', 'length', 'high',
    'low', 'inttostr', 'format', 'sizeof');
  { the methods a record declares as class operators the compiler calls by itself; the index does not mark them as operators }
  RECORD_OPERATORS: array[0..32] of string = ('implicit', 'explicit', 'assign', 'initialize', 'finalize', 'add', 'subtract', 'multiply',
    'divide', 'intdivide', 'modulus', 'equal', 'notequal', 'greaterthan', 'greaterthanorequal', 'lessthan', 'lessthanorequal', 'negative',
    'positive', 'logicalnot', 'logicaland', 'logicalor', 'bitwiseand', 'bitwiseor', 'in', 'inc', 'dec', 'trunc', 'round', 'leftshift',
    'rightshift', 'logicalxor', 'bitwisexor');
  TYPE_KINDS = [skClass, skInterface, skRecord, skEnum, skTypeAlias, skClassRef];
  { a record in a record in an alias ..: deeper than this is not proved }
  MAX_TYPE_DEPTH = 8;

type
  { what a type does behind the source text's back }
  TTypeUse = (tuUnknown, tuPlain, tuRecordOperator, tuInterface);

  { one proof: the file, its parse, and the open index (nil without one) }
  TProof = record
    Path   : string      ;
    Src    : TBytes      ;
    Root   : TTSNode     ;
    Store  : ISymbolStore;
    FileId : Int64       ;
    Why    : string      ;
    RtlCall: Boolean     ;
    function Open(const AFile: string): Boolean;
    function Fail(const AReason: string): Boolean;
    function Txt(const N: TTSNode): string;
    function Symbol(const N: TTSNode; out ASymbol: TSymbol): Boolean;
    function InMethod(const N: TTSNode): Boolean;
    function ResultType(const N: TTSNode; out AType: string): Boolean;
    function UseOf(const AType: string; ADepth: Integer = 0): TTypeUse;
    function Name(const N: TTSNode; out AType: string; AConst: Boolean): Boolean;
    function Storage(const N: TTSNode; out AType: string; AConst: Boolean = False): Boolean;
    function Qualifier(const N: TTSNode): Boolean;
    function Subscripts(const N: TTSNode; var AType: string): Boolean;
    function Expr(const N: TTSNode): Boolean;
    function RtlFunction(const N: TTSNode): Boolean;
  end;

{ a type's text without blanks and in lower case, `type X` read as X }
function NormType(const AType: string): string;
begin
  Result:= LowerCase(TRegEx.Replace(TRegEx.Replace(AType, '^\s*type\s+', '', [roIgnoreCase]), '\s+', ''));
end;

{ the element type behind ADims subscripts of the array type AType (normalised), '' when it is no such array }
function ElementType(const AType: string; ADims: Integer): string;
var
  M: TMatch;
begin
  Result:= AType;
  while (ADims > 0) and (Result <> '') do
  begin
    Dec(ADims);
    if MatchStr(Result, ['string', 'unicodestring', 'ansistring', 'widestring', 'rawbytestring', 'utf8string', 'shortstring']) then
    begin
      Result:= 'char';
      Continue;
    end;
    M:= TRegEx.Match(Result, '^(?:system\.)?tarray<(.*)>$');  // dl:ok regex-created-in-loop@2c1c -- REVIEWED 2026-12-25 CLAIMS27-B: one pass per array dimension
    if M.Success then
    begin
      Result:= M.Groups[1].Value;
      Continue;
    end;
    { `array[0..1,0..1]of X`: the first bound goes }
    M:= TRegEx.Match(Result, '^((?:packed)?array\[)[^,\]]*,(.*)$');  // dl:ok regex-created-in-loop@fb6d -- REVIEWED 2026-12-25 CLAIMS27-B: one pass per array dimension
    if M.Success then
    begin
      Result:= M.Groups[1].Value + M.Groups[2].Value;
      Continue;
    end;
    M:= TRegEx.Match(Result, '^(?:packed)?array(?:\[[^\]]*\])?of(.*)$');  // dl:ok regex-created-in-loop@4634 -- REVIEWED 2026-12-25 CLAIMS27-B: one pass per array dimension
    Result:= if M.Success then M.Groups[1].Value else '';
  end;
end;

{ N stands behind the `do` of a with statement }
function InWithBody(const N: TTSNode): Boolean;
var
  Cur: TTSNode;
begin
  Cur:= N.Parent;
  while not Cur.IsNull do
  begin
    if Cur.NodeType = 'with' then
      for var I: Integer:= 0 to Cur.ChildCount - 1 do
        if (Cur.Child(I).NodeType = 'kDo') and (Cur.Child(I).StartByte < N.StartByte) then Exit(True);
    Cur:= Cur.Parent;
  end;
  Result:= False;
end;

{ ---- TProof ---- }

function TProof.Open(const AFile: string): Boolean;
var
  PF: TParsedFile;
begin
  Self:= Default(TProof);
  Path:= AFile;
  PF:= TAstParseCache.Get(AFile);
  Result:= PF.Tree <> nil;
  if not Result then Exit(Fail('the file does not parse'));
  Src:= PF.Src;
  Root:= PF.Tree.RootNode;
  Store:= AutofixStore;
  if Store = nil then Exit;
  var Own: TArray<TSymbol>:= Store.FindSymbolsByFile(AFile);
  if Length(Own) > 0 then FileId:= Own[0].FileId;
end;

{ always False: the first reason stays }
function TProof.Fail(const AReason: string): Boolean;
begin
  if Why = '' then Why:= AReason;
  Result:= False;
end;

function TProof.Txt(const N: TTSNode): string;
begin
  if N.IsNull then Exit('');
  Result:= TEncoding.UTF8.GetString(Src, Integer(N.StartByte), Integer(N.EndByte) - Integer(N.StartByte));
end;

{ the declaration the index binds the identifier N to }
function TProof.Symbol(const N: TTSNode; out ASymbol: TSymbol): Boolean;
var
  R: TReference;
begin
  ASymbol:= Default(TSymbol);
  if (Store = nil) or (FileId = 0) then Exit(False);
  R:= Store.FindReferenceAt(FileId, Integer(N.StartPoint.Row) + 1, TAstParseCache.CharCol(Path, N.StartPoint));
  { an index older than the file answers for other text }
  Result:= (R.SymbolId > 0) and SameText(R.NameText, Txt(N));
  if Result then ASymbol:= Store.GetSymbolById(R.SymbolId);
end;

{ N stands in the body of a method, or of a routine nested in one }
function TProof.InMethod(const N: TTSNode): Boolean;
var
  Cur, Hdr: TTSNode;
begin
  Cur:= N.Parent;
  while not Cur.IsNull do
  begin
    if Cur.NodeType = 'defProc' then
    begin
      Hdr:= Cur.ChildByField('header');
      if (not Hdr.IsNull) and Txt(Hdr.ChildByField('name')).Contains('.') then Exit(True);
    end;
    Cur:= Cur.Parent;
  end;
  Result:= False;
end;

{ the result type of the function around N; False outside of one }
function TProof.ResultType(const N: TTSNode; out AType: string): Boolean;
var
  Cur, Hdr: TTSNode;
begin
  AType:= '';
  Cur:= N.Parent;
  while not Cur.IsNull and (Cur.NodeType <> 'defProc') do
  begin
    if Cur.NodeType = 'lambda' then Exit(False);
    Cur:= Cur.Parent;
  end;
  if Cur.IsNull then Exit(False);
  Hdr:= Cur.ChildByField('header');
  if not Hdr.IsNull then AType:= NormType(Txt(Hdr.ChildByField('type')));
  Result:= AType <> '';
end;

{ What storing, copying or releasing a value of AType (normalised) can run. tuUnknown: neither the list nor the index knows it. }
function TProof.UseOf(const AType: string; ADepth: Integer): TTypeUse;
var
  S, C  : TSymbol;
  Hits  : Integer;
  Leaf  : string ;
  One   : TTypeUse;
  Member: TTypeUse;
begin
  if (AType = '') or (ADepth > MAX_TYPE_DEPTH) then Exit(tuUnknown);
  if MatchStr(AType, PLAIN_TYPES) or AType.StartsWith('^') or AType.StartsWith('setof') or AType.StartsWith('classof') then Exit(tuPlain);
  if TRegEx.IsMatch(AType, '^(system\.)?tarray<|^(packed)?array(\[|of)') then Exit(UseOf(ElementType(AType, 1), ADepth + 1));
  Leaf:= TRegEx.Replace(TRegEx.Replace(AType, '<.*$', ''), '^.*\.', '');
  if (Store = nil) or (Leaf = '') then Exit(tuUnknown);
  Result:= tuPlain;
  Hits:= 0;
  for S in Store.FindSymbolsByNameOfKinds(Leaf, TYPE_KINDS) do
  begin
    Inc(Hits);
    One:= tuPlain;
    case S.Kind of
      skInterface: One:= tuInterface;
      skTypeAlias: One:= UseOf(NormType(S.Signature), ADepth + 1);
      skRecord:
        for C in Store.FindAllChildSymbols(S.Id) do
        begin
          if (C.Kind in [skMethod, skFunction, skProcedure]) and MatchText(C.Name, RECORD_OPERATORS) then One:= tuRecordOperator
          else if C.Kind = skField then
          begin
            Member:= UseOf(NormType(C.Signature), ADepth + 1);
            if (Member <> tuPlain) and (One <> tuRecordOperator) then One:= Member;
          end;
          if One = tuRecordOperator then Break;
        end;
    end;
    if (One <> tuPlain) and (Result <> tuRecordOperator) then Result:= One;
  end;
  if Hits = 0 then Result:= tuUnknown;
end;

{ Is the identifier N a variable, parameter or field (or, with AConst, a constant or enum value)? AType: its declared type. }
function TProof.Name(const N: TTSNode; out AType: string; AConst: Boolean): Boolean;
var
  S : TSymbol;
  Nm: string ;
begin
  AType:= '';
  Nm:= Txt(N);
  if InWithBody(N) then Exit(Fail(Format('%s stands inside a with statement', [Nm])));
  if SameText(Nm, 'Result') and ResultType(N, AType) then Exit(True);
  if DeclaredInRoutine(Root, Src, N.StartByte, Nm, AType) then
  begin
    AType:= NormType(AType);
    Exit(True);
  end;
  if not Symbol(N, S) then
    Exit(Fail(Format('%s is not proved to be a variable, a parameter or a field%s', [Nm, if Store = nil then ' (no index)' else ''])));
  AType:= NormType(S.Signature);
  case S.Kind of
    skField, skLocalVar, skParam: Result:= True;
    skVarDecl:
      Result:= (not InMethod(N)) or Fail(Format('%s is a unit variable, which a property of an ancestor may hide in a method', [Nm]));
    skConstDecl, skEnumValue: Result:= AConst or Fail(Format('%s is a constant', [Nm]));
    skProperty: Result:= Fail(Format('%s is a property, whose access may run code', [Nm]));
    else Result:= Fail(Format('%s may run code', [Nm]));
  end;
end;

{ N names a type or a unit: the left side of `TColor.Red`, `System.Math.X` }
function TProof.Qualifier(const N: TTSNode): Boolean;
var
  S: TSymbol;
begin
  if N.NodeType = 'exprDot' then Exit(Qualifier(N.ChildByField('rhs')));
  Result:= (N.NodeType = 'identifier') and Symbol(N, S) and (S.Kind in TYPE_KINDS + [skUnit]);
end;

{ the subscripts of the exprSubscript N: they run no code, and AType is the array they read; AType becomes the element }
function TProof.Subscripts(const N: TTSNode; var AType: string): Boolean;
var
  Args: TTSNode;
  Dims: Integer;
  S   : TSymbol;
  Elem: string ;
begin
  Dims:= 0;
  Args:= N.ChildByField('args');
  if Args.IsNull then Exit(Fail('a subscript is not readable'));
  for var I: Integer:= 0 to Args.NamedChildCount - 1 do
  begin
    if Args.NamedChild(I).NodeType = 'comment' then Continue;
    Inc(Dims);
    if not Expr(Args.NamedChild(I)) then Exit(False);
  end;
  Elem:= ElementType(AType, Dims);
  if (Elem = '') and (Store <> nil) then
    for S in Store.FindSymbolsByNameOfKinds(AType, [skTypeAlias]) do Elem:= ElementType(NormType(S.Signature), Dims);
  if Elem = '' then Exit(Fail(Format('%s is not proved to be an array, a default property may run code', [Txt(N.ChildByField('entity'))])));
  AType:= Elem;
  Result:= True;
end;

{ Is N a path of plain storage: a variable, a field behind one, an array element, a dereference? }
function TProof.Storage(const N: TTSNode; out AType: string; AConst: Boolean): Boolean;  // dl:ok too-many-exit-points@b85b -- REVIEWED 2026-12-25 CLAIMS27-B: one guard clause per shape that is not proved
var
  Kind    : string ;
  L, R    : TTSNode;
  LeftType: string ;
  S       : TSymbol;
begin
  AType:= '';
  if N.IsNull then Exit(Fail('the expression is not readable'));
  Kind:= N.NodeType;
  if Kind = 'identifier' then
  begin
    if SameText(Txt(N), 'Self') then Exit(True);
    Exit(Name(N, AType, AConst));
  end;
  if Kind = 'exprSubscript' then Exit(Storage(N.ChildByField('entity'), AType, AConst) and Subscripts(N, AType));
  if Kind <> 'exprDot' then Exit(Fail(Format('%s is not plain storage', [Txt(N)])));
  L:= N.ChildByField('lhs');
  R:= N.ChildByField('rhs');
  if L.IsNull or R.IsNull or (R.NodeType <> 'identifier') then Exit(Fail(Format('%s is not plain storage', [Txt(N)])));
  if not Symbol(R, S) then
    Exit(Fail(Format('%s is not proved to be a field%s', [Txt(N), if Store = nil then ' (no index)' else ''])));
  AType:= NormType(S.Signature);
  if S.Kind = skProperty then Exit(Fail(Format('%s is a property, whose access may run code', [Txt(N)])));
  if S.Kind = skField then Exit(Qualifier(L) or Storage(L, LeftType));
  if (S.Kind = skVarDecl) or (AConst and (S.Kind in [skConstDecl, skEnumValue])) then
    Exit(Qualifier(L) or Fail(Format('%s is not plain storage', [Txt(N)])));
  Result:= Fail(Format('%s may run code', [Txt(N)]));
end;

{ N names one of PURE_RTL and no routine of this project }
function TProof.RtlFunction(const N: TTSNode): Boolean;
var
  S: TSymbol;
begin
  Result:= RtlCall and MatchText(Txt(N), PURE_RTL) and ((not Symbol(N, S)) or S.QualifiedName.StartsWith('System.', True));
end;

function TProof.Expr(const N: TTSNode): Boolean;  // dl:ok too-many-exit-points@c026 -- REVIEWED 2026-12-25 CLAIMS27-B: one guard clause per node kind
var
  Kind: string ;
  Ty  : string ;
  Args: TTSNode;
begin
  if N.IsNull then Exit(Fail('the expression is not readable'));
  Kind:= N.NodeType;
  if MatchStr(Kind, ['identifier', 'exprDot', 'exprSubscript']) then
  begin
    if not Storage(N, Ty, True) then Exit(False);
    Exit((UseOf(Ty) <> tuRecordOperator) or Fail(Format('the type of %s has class operators', [Txt(N)])));
  end;
  if MatchStr(Kind, ['literalNumber', 'literalString', 'literalChar', 'comment']) then Exit(True);
  if (Length(Kind) > 1) and (Kind[1] = 'k') and CharInSet(Kind[2], ['A'..'Z']) then
    Exit((Kind <> 'kAs') or Fail('an `as` may run code'));
  if Kind = 'exprCall' then
  begin
    if not RtlFunction(N.ChildByField('entity')) then Exit(Fail(Format('it calls %s', [Txt(N.ChildByField('entity'))])));
    Args:= N.ChildByField('args');
    Exit(Args.IsNull or Expr(Args));
  end;
  if not MatchStr(Kind, ['exprBinary', 'exprUnary', 'exprParens', 'exprBrackets', 'exprArgs', 'range']) then
    Exit(Fail(Format('%s may run code', [Txt(N)])));
  for var I: Integer:= 0 to N.NamedChildCount - 1 do
    if not Expr(N.NamedChild(I)) then Exit(False);
  Result:= True;
end;

{ ---- entries ---- }

{ the innermost node of kind AKind whose span starts at the finding }
function NodeOfFinding(const AProof: TProof; const AFinding: TLintFinding; const AKind: string): TTSNode;
var
  Cur   : TTSNode;
  Row   : Integer;
  Col   : Integer;
  Deeper: Boolean;

  function Holds(const N: TTSNode): Boolean;
  begin
    Result:= ((Integer(N.StartPoint.Row) < Row) or ((Integer(N.StartPoint.Row) = Row) and (Integer(N.StartPoint.Column) <= Col)))  // dl:ok boolean-expression-complexity@b88f -- REVIEWED 2026-12-25 CLAIMS27-B: start before and end after, on row and column
      and ((Integer(N.EndPoint.Row) > Row) or ((Integer(N.EndPoint.Row) = Row) and (Integer(N.EndPoint.Column) > Col)));
  end;

begin
  Result:= Default(TTSNode);
  Row:= AFinding.StartLine - 1;
  Col:= TAstParseCache.ByteCol(AProof.Path, AFinding.StartLine, AFinding.StartCol) - 1;
  Cur:= AProof.Root;
  repeat
    Deeper:= False;
    if (Cur.NodeType = AKind) and (Integer(Cur.StartPoint.Row) = Row) and (Integer(Cur.StartPoint.Column) = Col) then Result:= Cur;
    for var I: Integer:= 0 to Cur.NamedChildCount - 1 do
      if Holds(Cur.NamedChild(I)) then
      begin
        Cur:= Cur.NamedChild(I);
        Deeper:= True;
        Break;
      end;
  until not Deeper;
end;

function SelfAssignmentIsPlain(const AFinding: TLintFinding; out AReason: string): Boolean;
var
  P   : TProof ;
  N   : TTSNode;
  Ty  : string ;
begin
  Result:= P.Open(AFinding.FilePath);
  if Result then
  begin
    N:= NodeOfFinding(P, AFinding, 'assignment');
    Result:= if N.IsNull then P.Fail('no assignment starts here') else P.Storage(N.ChildByField('lhs'), Ty);
    if Result and (P.UseOf(Ty) = tuRecordOperator) then Result:= P.Fail('its type is a record with class operators');
  end;
  AReason:= if Result then '' else P.Why;
end;

{ every identifier AName under N }
procedure CollectName(const AProof: TProof; const N: TTSNode; const AName: string; var AHits: TArray<TTSNode>);
begin
  if N.IsNull then Exit;
  if (N.NodeType = 'identifier') and SameText(AProof.Txt(N), AName) then AHits:= AHits + [N];
  for var I: Integer:= 0 to N.NamedChildCount - 1 do CollectName(AProof, N.NamedChild(I), AName, AHits);
end;

function Mentions(const AProof: TProof; const N: TTSNode; const AName: string): Boolean;
var
  Hits: TArray<TTSNode>;
begin
  Hits:= nil;
  CollectName(AProof, N, AName, Hits);
  Result:= Length(Hits) > 0;
end;

{ N writes the plain name AName and does not read it }
function WritesOnly(const AProof: TProof; const N: TTSNode; const AName: string): Boolean;
begin
  Result:= (not N.IsNull) and (N.NodeType = 'assignment') and (N.ChildByField('operator').NodeType = 'kAssign')
    and (N.ChildByField('lhs').NodeType = 'identifier') and SameText(AProof.Txt(N.ChildByField('lhs')), AName)
    and not Mentions(AProof, N.ChildByField('rhs'), AName);
end;

{ the first statement of a begin..end block, or N itself }
function FirstStatement(const N: TTSNode): TTSNode;
begin
  Result:= N;
  if N.IsNull or (N.NodeType <> 'block') then Exit;
  Result:= Default(TTSNode);
  for var I: Integer:= 0 to N.NamedChildCount - 1 do
    if not MatchStr(N.NamedChild(I).NodeType, ['comment', 'pp', 'kBegin']) then Exit(N.NamedChild(I));
end;

{ Nobody reads the old value of AName behind the `if` AIf: it is a local of the innermost routine, no nested routine or anonymous
  method names it, no loop around the `if` names it outside of the `if`, and each statement behind the `if` that names it writes it first. }
function OldValueUnread(var AProof: TProof; const AIf: TTSNode; const AName: string): Boolean;
var
  Body, Def, Up, N, Loop: TTSNode        ;
  Hits                  : TArray<TTSNode>;
  Owned                 : Boolean        ;

  { the statements behind AFrom in its list, up to the first one that writes AName for sure }
  function RestIsSafe(const AFrom: TTSNode; out AWritten: Boolean): Boolean;
  begin
    AWritten:= False;
    for var I: Integer:= 0 to AFrom.Parent.NamedChildCount - 1 do
    begin
      var S: TTSNode:= AFrom.Parent.NamedChild(I);
      if (S.StartByte < AFrom.EndByte) or not Mentions(AProof, S, AName) then Continue;
      if WritesOnly(AProof, S, AName) then
      begin
        AWritten:= True;
        Exit(True);
      end;
      { `if C then begin X:= ..; .. X .. end;` reads its own value }
      if not ((S.NodeType = 'if') and (not Mentions(AProof, S.ChildByField('condition'), AName))
        and WritesOnly(AProof, FirstStatement(S.ChildByField('then')), AName)) then Exit(False);
    end;
    Result:= True;
  end;

begin
  Def:= AIf.Parent;
  Body:= AIf;
  while (not Def.IsNull) and (Def.NodeType <> 'defProc') do
  begin
    if Def.NodeType = 'lambda' then Exit(AProof.Fail('it stands in an anonymous method'));
    Body:= Def;
    Def:= Def.Parent;
  end;
  if Def.IsNull then Exit(AProof.Fail('it stands in no routine'));
  if TRegEx.IsMatch(AProof.Txt(Body), '\bgoto\b', [roIgnoreCase]) then Exit(AProof.Fail('the routine has a goto'));
  if TRegEx.IsMatch(TAstParseCache.InactiveText(AProof.Path, Integer(Def.StartPoint.Row) + 1, Integer(Def.EndPoint.Row) + 1),
    '\b' + AName + '\b', [roIgnoreCase]) then
    Exit(AProof.Fail(Format('a conditional branch this build leaves out uses %s', [AName])));
  Hits:= nil;
  CollectName(AProof, Def, AName, Hits);
  Owned:= False;
  Loop:= Default(TTSNode);
  Up:= AIf.Parent;
  while Up.StartByte > Body.StartByte do
  begin
    if MatchStr(Up.NodeType, ['for', 'foreach', 'while', 'repeat']) then Loop:= Up;
    Up:= Up.Parent;
  end;
  for N in Hits do
  begin
    if (N.StartByte < Body.StartByte) or (N.StartByte >= Body.EndByte) then
    begin
      { outside of the body only its own declaration }
      if (N.Parent.NodeType = 'declVar') and (N.Parent.Parent.Parent.StartByte = Def.StartByte) and (N.Parent.Parent.Parent.NodeType = 'defProc') then
        Owned:= True
      else
        Exit(AProof.Fail(Format('%s keeps its old value when the key is missing, and other code can read it', [AName])));
      Continue;
    end;
    Up:= N.Parent;
    while Up.StartByte > Body.StartByte do
    begin
      if MatchStr(Up.NodeType, ['lambda', 'with']) then Exit(AProof.Fail(Format('%s is used in a shape that is not proved', [AName])));
      Up:= Up.Parent;
    end;
    if MatchStr(N.Parent.NodeType, ['varDef', 'varAssignDef']) then Owned:= True;
    if (N.Parent.NodeType = 'exprUnary') and AProof.Txt(N.Parent).StartsWith('@') then
      Exit(AProof.Fail(Format('the address of %s is taken', [AName])));
    if (not Loop.IsNull) and (N.StartByte >= Loop.StartByte) and (N.StartByte < Loop.EndByte)
      and ((N.StartByte < AIf.StartByte) or (N.StartByte >= AIf.EndByte)) then
      Exit(AProof.Fail(Format('%s keeps its old value when the key is missing, and the next pass of the loop can read it', [AName])));
  end;
  if not Owned then Exit(AProof.Fail(Format('%s keeps its old value when the key is missing, and it is no local of the routine', [AName])));
  { outward: behind the `if` in its own list, then behind each statement that holds that list }
  Up:= AIf;
  while Up.StartByte > Body.StartByte do
  begin
    if MatchStr(Up.Parent.NodeType, ['block', 'statements']) then
    begin
      var Written: Boolean;
      if not RestIsSafe(Up, Written) then
        Exit(AProof.Fail(Format('%s keeps its old value when the key is missing, and code behind the if reads it', [AName])));
      { an exception or an exit may skip the write: a try around it is not proved }
      if Written and (Up.Parent.StartByte = Body.StartByte) then Exit(True);
    end
    { the other branches of an if or a case do not run after this one; an except or finally part does }
    else if not MatchStr(Up.Parent.NodeType, ['ifElse', 'case', 'caseCase']) then
      for N in Hits do
        if (N.StartByte >= Up.EndByte) and (N.StartByte < Up.Parent.EndByte) then
          Exit(AProof.Fail(Format('%s keeps its old value when the key is missing, and code behind the if reads it', [AName])));
    Up:= Up.Parent;
  end;
  Result:= True;
end;

{ the statement right before the `if` sets AName to the value TryGetValue gives it when the key is missing }
function IsDefaultBefore(var AProof: TProof; const AIf: TTSNode; const AName: string): Boolean;
var
  Prev: TTSNode;
  Rhs : TTSNode;
begin
  Prev:= Default(TTSNode);
  if MatchStr(AIf.Parent.NodeType, ['block', 'statements']) then
    for var I: Integer:= 0 to AIf.Parent.NamedChildCount - 1 do
    begin
      if AIf.Parent.NamedChild(I).StartByte >= AIf.StartByte then Break;
      if AIf.Parent.NamedChild(I).NodeType <> 'comment' then Prev:= AIf.Parent.NamedChild(I);
    end;
  Result:= WritesOnly(AProof, Prev, AName);
  if not Result then Exit;
  Rhs:= Prev.ChildByField('rhs');
  Result:= MatchText(AProof.Txt(Rhs), ['nil', '0', '0.0', '''''', 'False'])
    and (Trim(TAstParseCache.InactiveText(AProof.Path, Integer(Prev.StartPoint.Row) + 1, Integer(AIf.StartPoint.Row) + 1)) = '');
end;

{ the value type in the declaration `TDictionary<K, V>` (normalised), '' for any other type }
function DictionaryValueType(const AType: string): string;
var
  M    : TMatch ;
  Depth: Integer;
begin
  Result:= '';
  M:= TRegEx.Match(AType, '^(?:system\.generics\.collections\.)?t(?:object)?dictionary<(.*)>$');
  if not M.Success then Exit;
  Depth:= 0;
  var Args: string:= M.Groups[1].Value;
  for var I: Integer:= 1 to Length(Args) do
    case Args[I] of
      '<', '(', '[': Inc(Depth);
      '>', ')', ']': Dec(Depth);
      ',': if Depth = 0 then Exit(Copy(Args, I + 1, MaxInt));
      else { part of a name }
    end;
end;

function TryGetValueKeepsMeaning(const AFinding: TLintFinding; out AReason: string): Boolean;
var
  P                    : TProof ;
  IfN, Cond, Dict, Key : TTSNode;
  Store, Target        : TTSNode;
  DictType, VarType, Nm: string ;

  function Prove: Boolean;
  begin
    IfN:= NodeOfFinding(P, AFinding, 'if');
    if IfN.IsNull then Exit(P.Fail('no if statement starts here'));
    Cond:= IfN.ChildByField('condition');
    Store:= FirstStatement(IfN.ChildByField('then'));
    if Cond.IsNull or (Cond.NodeType <> 'exprCall') or (Cond.ChildByField('entity').NodeType <> 'exprDot') or Store.IsNull
      or (Store.NodeType <> 'assignment') then Exit(P.Fail('the shape is not proved'));
    Dict:= Cond.ChildByField('entity').ChildByField('lhs');
    Key:= Cond.ChildByField('args');
    Target:= Store.ChildByField('lhs');
    if not (P.Storage(Dict, DictType) and P.Expr(Key) and P.Storage(Target, VarType)) then Exit(False);
    if Target.NodeType <> 'identifier' then Exit(P.Fail('the target is no plain name'));
    Nm:= P.Txt(Target);
    if Mentions(P, Cond, Nm) then Exit(P.Fail(Format('%s is part of the condition', [Nm])));
    if DictionaryValueType(DictType) <> VarType then
      Exit(P.Fail(Format('the type of %s is not proved to be the value type of the dictionary, which TryGetValue needs', [Nm])));
    case P.UseOf(VarType) of
      tuPlain    : Result:= True;
      tuInterface: Result:= True;
      else Result:= P.Fail(Format('its type %s is not known, or has class operators', [VarType]));
    end;
    if not Result then Exit;
    if IsDefaultBefore(P, IfN, Nm) then Exit(True);
    { a missing key would release the old interface earlier }
    if P.UseOf(VarType) <> tuPlain then Exit(P.Fail(Format('%s keeps its old value when the key is missing', [Nm])));
    Result:= OldValueUnread(P, IfN, Nm);
  end;

begin
  Result:= P.Open(AFinding.FilePath) and Prove;
  AReason:= if Result then '' else P.Why;
end;

function RunsNoCode(const AFile: string; const ASource: TBytes; const ANode: TTSNode; out AReason: string; ARtlCalls: Boolean): Boolean;
var
  P: TProof;
begin
  Result:= P.Open(AFile);
  P.Src:= ASource;
  P.RtlCall:= ARtlCalls;
  Result:= Result and P.Expr(ANode);
  AReason:= if Result then '' else P.Why;
end;

function StoreRunsNoCode(const AFile: string; const ASource: TBytes; const ANode: TTSNode; out AReason: string): Boolean;
var
  P : TProof;
  Ty: string;
begin
  Result:= P.Open(AFile);
  P.Src:= ASource;
  Result:= Result and P.Storage(ANode.ChildByField('lhs'), Ty) and P.Expr(ANode.ChildByField('rhs'));
  if Result then
    case P.UseOf(Ty) of
      tuUnknown       : Result:= P.Fail(Format('its type %s is not known', [Ty]));
      tuRecordOperator: Result:= P.Fail('its type is a record with class operators');
      tuInterface     : Result:= P.Fail('the store may release an interface');
      else Result:= True;
    end;
  AReason:= if Result then '' else P.Why;
end;

function CallPartsRunNoCode(const AFinding: TLintFinding; out AReason: string): Boolean;
var
  P             : TProof ;
  N, Entity, Arg: TTSNode;
  Ty            : string ;
begin
  Result:= P.Open(AFinding.FilePath);
  if Result then
  begin
    P.RtlCall:= True;
    N:= NodeOfFinding(P, AFinding, 'exprCall');
    Entity:= if N.IsNull then NodeOfFinding(P, AFinding, 'exprDot') else N.ChildByField('entity');
    if (not Entity.IsNull) and (Entity.NodeType = 'exprDot') then
      Result:= P.Qualifier(Entity.ChildByField('lhs')) or P.Storage(Entity.ChildByField('lhs'), Ty);
    if Result and not N.IsNull then
    begin
      Arg:= N.ChildByField('args');
      Result:= Arg.IsNull or P.Expr(Arg);
    end;
  end;
  AReason:= if Result then '' else P.Why;
end;

end.
