unit DRagLint.Lint.FixProof;  // dl:ok cycle-participant-unit@7d30 -- REVIEWED 2026-12-28 STYLEFIX312: Autofix, FixProof and the proofs of single rules are one group; every way back is an implementation-section uses

{ 2.7 CLAIMS27-B. A fix that deletes a statement or an expression keeps the program's behaviour only when the deleted
  text runs no code. The text alone cannot tell: `RowCount:= RowCount` runs a setter when RowCount is a property,
  `X:= NextId` calls a function, `G:= TGate.Create` creates an object and `M:= 5` runs a class operator. This unit answers
  from the declarations: the routine's own locals and parameters from the source, everything else from the open index.
  What neither shows is not proved, and the fixer leaves the code as it is. }

interface

uses
  System.SysUtils
  , System.Classes
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

type
  /// <summary>What a type does behind the source text's back when a value of it is stored, copied or released.</summary>
  TTypeUse = (tuUnknown, tuPlain, tuRecordOperator, tuInterface);

  /// <summary>One proof: the file, its parse, and the open index (nil without one).</summary>
  /// <remarks>Open first. A member that answers False leaves the first reason in Why. Reads the file through TAstParseCache and the
  /// index through AutofixStore; not thread-safe.</remarks>
  TProof = record
    /// <summary>The file.</summary>
    Path   : string      ;
    /// <summary>The parsed bytes.</summary>
    Src    : TBytes      ;
    /// <summary>The root node.</summary>
    Root   : TTSNode     ;
    /// <summary>The index of the --fix run, or nil.</summary>
    Store  : ISymbolStore;
    /// <summary>The file's id in Store, 0 when it is not in there.</summary>
    FileId : Int64       ;
    /// <summary>The first reason a member failed for.</summary>
    Why    : string      ;
    /// <summary>True lets Expr accept the RTL functions without an effect.</summary>
    RtlCall: Boolean     ;
    /// <summary>Starts a proof about AFile.</summary>
    /// <param name="AFile">The file.</param>
    /// <returns>False when it does not parse.</returns>
    function Open(const AFile: string): Boolean;
    /// <summary>Notes why the place is not proved; the first reason stays.</summary>
    /// <param name="AReason">The reason, worded to follow a colon.</param>
    /// <returns>Always False.</returns>
    function Fail(const AReason: string): Boolean;
    /// <summary>The source text of N, '' for a null node.</summary>
    /// <param name="N">The node.</param>
    /// <returns>The text.</returns>
    function Txt(const N: TTSNode): string;
    /// <summary>The declaration the index binds the identifier N to.</summary>
    /// <param name="N">The identifier.</param>
    /// <param name="ASymbol">Out: the symbol.</param>
    /// <returns>False without an index, for an unbound name, and when the index holds other text at this place.</returns>
    function Symbol(const N: TTSNode; out ASymbol: TSymbol): Boolean;
    /// <summary>Stands N in the body of a method, or of a routine nested in one?</summary>
    /// <param name="N">The node.</param>
    /// <returns>True for a routine whose name has a class before it.</returns>
    function InMethod(const N: TTSNode): Boolean;
    /// <summary>The result type of the function around N.</summary>
    /// <param name="N">The node.</param>
    /// <param name="AType">Out: the type (NormType).</param>
    /// <returns>False outside of a function and in an anonymous one.</returns>
    function ResultType(const N: TTSNode; out AType: string): Boolean;
    /// <summary>What storing, copying or releasing a value of a type can run.</summary>
    /// <param name="AType">The type (NormType).</param>
    /// <param name="ADepth">Nesting so far; callers leave it out.</param>
    /// <returns>tuUnknown when neither the list of plain types nor an index knows it.</returns>
    function UseOf(const AType: string; ADepth: Integer = 0): TTypeUse;
    /// <summary>Is the identifier N a variable, a parameter or a field?</summary>
    /// <param name="N">The identifier.</param>
    /// <param name="AType">Out: its declared type (NormType).</param>
    /// <param name="AConst">True accepts a constant or an enum value too.</param>
    /// <returns>True only when proved.</returns>
    function Name(const N: TTSNode; out AType: string; AConst: Boolean): Boolean;
    /// <summary>Is N a path of plain storage: a variable, a field behind one, an array element?</summary>
    /// <param name="N">The expression.</param>
    /// <param name="AType">Out: its type (NormType).</param>
    /// <param name="AConst">True accepts constants too.</param>
    /// <returns>True only when proved.</returns>
    function Storage(const N: TTSNode; out AType: string; AConst: Boolean = False): Boolean;
    /// <summary>Names N a type or a unit?</summary>
    /// <param name="N">The left side of a dot.</param>
    /// <returns>True only when the index says so.</returns>
    function Qualifier(const N: TTSNode): Boolean;
    /// <summary>Do the subscripts of N run no code, and is AType an array?</summary>
    /// <param name="N">The exprSubscript.</param>
    /// <param name="AType">The array type; becomes the element type.</param>
    /// <returns>True only when proved.</returns>
    function Subscripts(const N: TTSNode; var AType: string): Boolean;
    /// <summary>Does evaluating N run no code?</summary>
    /// <param name="N">The expression.</param>
    /// <returns>True only when proved.</returns>
    function Expr(const N: TTSNode): Boolean;
    /// <summary>Names N an RTL function without an effect, and RtlCall is set?</summary>
    /// <param name="N">The called name.</param>
    /// <returns>False for a routine of the project with such a name.</returns>
    function RtlFunction(const N: TTSNode): Boolean;
  end;

/// <summary>The first group of APattern in AText.</summary>
/// <param name="AText">The text to search; case is ignored.</param>
/// <param name="APattern">A pattern with one group.</param>
/// <returns>What the group caught; '' when nothing matches (TMatch.Groups[1] raises then).</returns>
function Caught(const AText, APattern: string): string;

/// <summary>A type's text without blanks and in lower case, `type X` read as X.</summary>
/// <param name="AType">The text.</param>
/// <returns>The form every AType of this unit has.</returns>
function NormType(const AType: string): string;

/// <summary>The own name of a type: without its unit and its type arguments.</summary>
/// <param name="AType">A type name as NormType gives it.</param>
/// <returns>The last part of the name.</returns>
function LeafOf(const AType: string): string;

/// <summary>Stands N behind the `do` of a with statement, whose object may hide the names in it?</summary>
/// <param name="N">The node.</param>
/// <returns>True inside of such a body.</returns>
function InWithBody(const N: TTSNode): Boolean;

/// <summary>The innermost node of a kind whose span starts at the finding.</summary>
/// <param name="AProof">The open proof.</param>
/// <param name="AFinding">The finding.</param>
/// <param name="AKind">The node kind.</param>
/// <returns>A null node when there is none.</returns>
function NodeOfFinding(const AProof: TProof; const AFinding: TLintFinding; const AKind: string): TTSNode;

/// <summary>Adds every identifier with a name under N.</summary>
/// <param name="AProof">The open proof.</param>
/// <param name="N">The node to search.</param>
/// <param name="AName">The name, any case.</param>
/// <param name="AHits">Gets the identifiers, in source order.</param>
procedure CollectName(const AProof: TProof; const N: TTSNode; const AName: string; var AHits: TArray<TTSNode>);

/// <summary>Is a name written under N?</summary>
/// <param name="AProof">The open proof.</param>
/// <param name="N">The node to search.</param>
/// <param name="AName">The name, any case.</param>
/// <returns>True when an identifier has it.</returns>
function Mentions(const AProof: TProof; const N: TTSNode; const AName: string): Boolean;

/// <summary>What a type is behind its aliases.</summary>
/// <param name="AProof">The open proof.</param>
/// <param name="AType">The type (NormType).</param>
/// <param name="ADepth">Nesting so far; callers leave it out.</param>
/// <returns>A built-in type's own name, or pointer / array / set / classref / routine / class / interface / record / enum; '' when it is
/// not known or two declarations of the name differ.</returns>
function BaseOf(const AProof: TProof; const AType: string; ADepth: Integer = 0): string;

/// <summary>The declaration behind a name: its kind and its type, for a function its result type.</summary>
/// <param name="AProof">The open proof.</param>
/// <param name="N">An identifier or a dotted path.</param>
/// <param name="AType">Out: the type (NormType).</param>
/// <param name="AKind">Out: the kind.</param>
/// <returns>False when it is not known.</returns>
function Declared(var AProof: TProof; const N: TTSNode; out AType: string; out AKind: TSymbolKind): Boolean;

/// <summary>The type of the value N: a name, a call, an array element.</summary>
/// <param name="AProof">The open proof.</param>
/// <param name="N">The expression.</param>
/// <param name="AType">Out: the type (NormType).</param>
/// <returns>False when it is not known.</returns>
function ValueType(var AProof: TProof; const N: TTSNode; out AType: string): Boolean;

/// <summary>N without the parentheses around it.</summary>
/// <param name="N">The expression.</param>
/// <returns>The inner expression, or N.</returns>
function Inner(const N: TTSNode): TTSNode;

/// <summary>Can evaluating N, which runs no code, still raise: a nil object, a bad index, a division, an overflow?</summary>
/// <param name="AProof">The open proof.</param>
/// <param name="N">The expression.</param>
/// <returns>False only when it cannot.</returns>
function CanRaise(var AProof: TProof; const N: TTSNode): Boolean;

/// <summary>Does a class, an ancestor of it or a class helper declare a method Free of its own?</summary>
/// <param name="AProof">The open proof.</param>
/// <param name="AClass">The class name.</param>
/// <returns>True too when the class is not known, or when a used unit is in no index (see HelperMayHaveFree).</returns>
function MayHaveOwnFree(const AProof: TProof; const AClass: string): Boolean;

/// <summary>The platform library stores of the running --fix, set by SetFixProofLibraries.</summary>
/// <returns>nil outside of a run and without a library.</returns>
function FixProofLibraries: TArray<ISymbolStore>;

/// <summary>Is the expression a Boolean for certain, and no Variant?</summary>
/// <param name="AProof">The opened unit.</param>
/// <param name="AExpr">The expression.</param>
/// <returns>False too when its type is not known.</returns>
function IsBoolean(var AProof: TProof; const AExpr: TTSNode): Boolean;

/// <summary>The element type behind the subscripts of an array type.</summary>
/// <param name="AType">The array type as NormType gives it.</param>
/// <param name="ADims">How many subscripts.</param>
/// <returns>'' when it is no such array.</returns>
function ElementType(const AType: string; ADims: Integer): string;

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

/// <summary>Is the fix of AFinding a rewrite whose result is NOT proved to be the same for every input at this place?</summary>
/// <param name="AFinding">The finding whose fix is about to be planned.</param>
/// <returns>False when the rule is none of IsProvedPerSite, or the place is proved; True when a Variant, an unknown type, a routine
/// type, a getter, an exception or another edge input could give another result.</returns>
/// <remarks>Reads AutofixStore and the libraries of SetFixProofLibraries; without them fewer places are proved.</remarks>
function ResultMayDiffer(const AFinding: TLintFinding): Boolean;

/// <summary>Why ResultMayDiffer is True for this finding.</summary>
/// <param name="AFinding">The finding.</param>
/// <returns>'' when it is False; else one reason, worded to follow a colon.</returns>
function WhyResultMayDiffer(const AFinding: TLintFinding): string;

/// <summary>Is the fix of the rule certain only where ResultMayDiffer proves the place?</summary>
/// <param name="ARuleId">The rule id; compared case-insensitively.</param>
/// <returns>True for the rules whose rewrite keeps the result for some operand types only.</returns>
function IsProvedPerSite(const ARuleId: string): Boolean;

/// <summary>Gives the proofs the platform library, for the types and members the project index does not hold.</summary>
/// <param name="ALibraries">The open library stores of the --fix run; nil for none. The caller keeps them open for the run.</param>
procedure SetFixProofLibraries(const ALibraries: TArray<ISymbolStore>);

/// <summary>Is the next code behind a position an `else`, which an if written there would take over?</summary>
/// <param name="ALines">The file.</param>
/// <param name="AEndLine">Line of the position, 1-based.</param>
/// <param name="AEndCol">Column of the position, 1-based.</param>
/// <returns>True when only blanks and comments stand before an `else`.</returns>
function ElseFollows(ALines: TStrings; AEndLine, AEndCol: Integer): Boolean;

implementation

uses
  DRagLint.Lint.InReach,
  System.StrUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Lint.QueryRules
  , DRagLint.Lint.Autofix  // dl:ok circular-uses@8bac -- REVIEWED 2026-12-28 STYLEFIX312: Autofix asks this unit whether a place is proved, from its implementation section
  , DRagLint.Lint.FixScope
  , DRagLint.V312.CallTarget
  , DRagLint.V312.StyleProof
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
  FLOAT_TYPES: array[0..11] of string = ('double', 'single', 'extended', 'real', 'real48', 'comp', 'currency', 'extended80', 'tdatetime', 'tdate',
    'ttime', 'float');
  VARIANT_TYPES: array[0..1] of string = ('variant', 'olevariant');
  BASE_CLASS = 'class';
  BASE_ROUTINE = 'routine';
  NIL_TYPES: array[0..11] of string = (BASE_CLASS, 'interface', 'pointer', 'array', 'classref', 'tobject', 'tclass', 'pchar', 'pansichar',
    'pwidechar', 'iinterface', 'iunknown');
  WHOLE_TYPES: array[0..14] of string = ('integer', 'longint', 'int64', 'cardinal', 'longword', 'dword', 'byte', 'word', 'shortint',
    'smallint', 'int8', 'int16', 'int32', 'uint8', 'uint16');
  ROUTINE_KINDS = [skFunction, skProcedure, skMethod];
  VARIABLE_KINDS = [skLocalVar, skParam, skField, skVarDecl];
  BOOLEAN_RTL: array[0..12] of string = ('assigned', 'odd', 'sametext', 'samestr', 'fileexists', 'directoryexists', 'supports', 'matchtext',
    'matchstr', 'startstext', 'endstext', 'containstext', 'inrange');
  INTEGER_RTL: array[0..5] of string = ('length', 'high', 'low', 'ord', 'pos', 'sizeof');
  STRING_RTL: array[0..5] of string = ('trim', 'uppercase', 'lowercase', 'inttostr', 'copy', 'format');
  { the rules whose rewrite keeps the result for some operand types only }
  PROVED_PER_SITE: array[0..24] of string = ('nil-comparison', 'redundant-assigned-free', 'ifthen-to-if-expression', 'write-only-local',
    'nonminimal-bool', 'collapsible-if', 'boolean-assign-if', 'boolean-result-returned-directly', 'manual-inrange', 'boolean-comparison-true',
    'empty-conditional', 'identical-then-else', 'overwrite-before-read', 'dead-store-before-out-arg', 'self-assignment', 'use-last-element',
    'identity-op', 'contains-before-remove', 'deprecated-rtl-function', 'uppercase-compare', 'unused-local',
    'ifthen-both-branches', 'explicit-default-property-reference', 'negated-condition-with-else', 'empty-argument-list');
  IFTHEN_ARGS = 3;
  RTL_ASSIGNED = 'Assigned';
  RTL_FREE_AND_NIL = 'FreeAndNil';
  OWN_ASSIGNED = 'a used unit may declare an Assigned of its own';
  { a record in a record in an alias ..: deeper than this is not proved }
  MAX_TYPE_DEPTH = 8;

var
  { the platform library of the --fix run }
  GLibraries: TArray<ISymbolStore>;

function Caught(const AText, APattern: string): string;
var
  M: TMatch;
begin
  M:= TRegEx.Match(AText, APattern, [roIgnoreCase]);
  Result:= if M.Success and (M.Groups.Count > 1) then M.Groups[1].Value else '';
end;

{ a type's text without blanks and in lower case, `type X` read as X }
function LeafOf(const AType: string): string;
begin
  var Args: Integer:= AType.IndexOf('<');
  Result:= if Args < 0 then AType else AType.Substring(0, Args);
  Result:= Result.Substring(Result.LastIndexOf('.') + 1);
end;

function NormType(const AType: string): string;
begin
  Result:= LowerCase(TRegEx.Replace(TRegEx.Replace(AType, '^\s*(?:type\s+|:)', '', [roIgnoreCase]), '\s+', ''));  { the index keeps the colon of a property that ends without a specifier }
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
  Hits  : TArray<TSymbol>;
  From  : ISymbolStore;
  Leaf  : string ;
  One   : TTypeUse;
  Member: TTypeUse;
begin
  if (AType = '') or (ADepth > MAX_TYPE_DEPTH) then Exit(tuUnknown);
  if MatchStr(AType, PLAIN_TYPES) or AType.StartsWith('^') or AType.StartsWith('setof') or AType.StartsWith('classof') then Exit(tuPlain);
  if TRegEx.IsMatch(AType, '^(system\.)?tarray<|^(packed)?array(\[|of)') then Exit(UseOf(ElementType(AType, 1), ADepth + 1));
  Leaf:= TRegEx.Replace(TRegEx.Replace(AType, '<.*$', ''), '^.*\.', '');
  if Leaf = '' then Exit(tuUnknown);
  From:= Store;
  Hits:= if From = nil then nil else From.FindSymbolsByNameOfKinds(Leaf, TYPE_KINDS);
  var InSight: Boolean:= InReach(From, FileId, Hits) <> nil;
  for var Lib: ISymbolStore in GLibraries do
    if not InSight then
    begin
      var OfLib: TArray<TSymbol>:= Lib.FindSymbolsByNameOfKinds(Leaf, TYPE_KINDS);
      { a type of the project that this file cannot see, and one of the library: which of them is meant is not proved }
      if (Hits <> nil) and (OfLib <> nil) then Exit(tuUnknown);
      if Hits <> nil then Continue;
      From:= Lib;
      Hits:= OfLib;
      InSight:= Hits <> nil;
    end;
  Result:= tuPlain;
  for S in Hits do
  begin
    One:= tuPlain;
    case S.Kind of
      skInterface: One:= tuInterface;
      skTypeAlias: One:= UseOf(NormType(S.Signature), ADepth + 1);
      skRecord:
        for C in From.FindAllChildSymbols(S.Id) do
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
  if Hits = nil then Result:= tuUnknown;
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
    for S in Store.FindSymbolsByNameOfKinds(AType, [skTypeAlias]) do
    begin
      var One: string:= ElementType(NormType(S.Signature), Dims);
      if (Elem <> '') and (One <> Elem) then Exit(Fail(Format('%s has two declarations', [AType])));
      Elem:= One;
    end;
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
    { FText:= Text: the value that was meant is missing, and without the statement nobody would see that }
    if Result and not SameText(P.Txt(N.ChildByField('lhs')), P.Txt(N.ChildByField('rhs'))) then
      Result:= P.Fail('the two sides are a property and its field: the value that was meant is missing');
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
  Result:= (not N.IsNull) and (N.NodeType = 'assignment') and (N.ChildByField('operator').NodeType = 'kAssign')  // dl:ok boolean-expression-complexity@9d60 -- REVIEWED 2026-12-25 INT27: one shape, read left to right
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
function OldValueUnread(var AProof: TProof; const AIf: TTSNode; const AName: string): Boolean;  // dl:ok too-many-exit-points@04e9, cyclomatic-complexity@e18d -- REVIEWED 2026-12-25 INT27: a proof, each guard refuses one shape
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
  DictType, VarType: string ;

  function Prove: Boolean;  // dl:ok too-many-exit-points@ba39 -- REVIEWED 2026-12-25 INT27: a proof, each guard gives its reason
  var
    Nm: string;
    Target: TTSNode;
    Store: TTSNode;
    Key: TTSNode;
    Dict: TTSNode;
    Cond: TTSNode;
    IfN: TTSNode;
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
    if P.UseOf(VarType) not in [tuPlain, tuInterface] then
      Exit(P.Fail(Format('its type %s is not known, or has class operators', [VarType])));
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

{ ---- result-may-differ: what a value-preserving rewrite rests on ---- }

procedure SetFixProofLibraries(const ALibraries: TArray<ISymbolStore>);
begin
  GLibraries:= ALibraries;
end;

function FixProofLibraries: TArray<ISymbolStore>;
begin
  Result:= GLibraries;
end;

{ the type declarations named ALeaf: of the project, else of the platform library; of both when the file sees none of the project }
function TypesNamed(const AProof: TProof; const ALeaf: string): TArray<TSymbol>;
begin
  Result:= nil;
  if AProof.Store <> nil then Result:= AProof.Store.FindSymbolsByNameOfKinds(ALeaf, TYPE_KINDS);
  if InReach(AProof.Store, AProof.FileId, Result) <> nil then Exit;
  var OfLib: TArray<TSymbol>:= nil;
  for var Lib: ISymbolStore in GLibraries do
    if OfLib = nil then OfLib:= Lib.FindSymbolsByNameOfKinds(ALeaf, TYPE_KINDS);
  Result:= Result + OfLib;
end;

{ What AType (normalised) is behind its aliases: a built-in type's own name, or pointer / array / set / classref / routine / class /
  interface / record / enum. '' when it is not known, or when two declarations of the name differ. }
function BaseOf(const AProof: TProof; const AType: string; ADepth: Integer = 0): string;  // dl:ok too-many-exit-points@dd0b -- REVIEWED 2026-12-25 CLAIMS27-B: one guard clause per spelling of a type
var
  One: string;
begin
  Result:= '';
  if (AType = '') or (ADepth > MAX_TYPE_DEPTH) then Exit;
  if MatchStr(AType, PLAIN_TYPES) or MatchStr(AType, VARIANT_TYPES) then Exit(AType);
  if AType[1] = '^' then Exit('pointer');
  if TRegEx.IsMatch(AType, '^(procedure|function|referenceto)') then Exit(BASE_ROUTINE);
  if TRegEx.IsMatch(AType, '^(system\.)?tarray<|^(packed)?array(\[|of)') then Exit('array');
  if AType.StartsWith('setof') then Exit('set');
  if AType.StartsWith('classof') then Exit('classref');
  for var S: TSymbol in TypesNamed(AProof, TRegEx.Replace(TRegEx.Replace(AType, '<.*$', ''), '^.*\.', '')) do
  begin
    { `BOOL = Winapi.Windows.BOOL`, `TObjectList = TObjectList<TObject>`: what it stands for has the same name and is asked itself }
    if (S.Kind = skTypeAlias) and SameText(S.Name, LeafOf(NormType(S.Signature))) then Continue;
    case S.Kind of
      skClass    : One:= BASE_CLASS;
      skInterface: One:= 'interface';
      skRecord   : One:= 'record';
      skEnum     : One:= 'enum';
      skClassRef : One:= 'classref';
      else One:= BaseOf(AProof, NormType(S.Signature), ADepth + 1);
    end;
    if (One = '') or ((Result <> '') and (Result <> One)) then Exit('');
    Result:= One;
  end;
end;

{ The declaration behind the name N (an identifier or a dotted path): its kind and its type; for a function its result type. }
function Declared(var AProof: TProof; const N: TTSNode; out AType: string; out AKind: TSymbolKind): Boolean;
var
  Leaf: TTSNode         ;
  S   : TSymbol         ;
  R   : TReference      ;
  Hits: TArray<TSymbol> ;
begin
  AType:= '';
  AKind:= skLocalVar;
  Leaf:= if N.NodeType = 'exprDot' then N.ChildByField('rhs') else N;
  if Leaf.IsNull or (Leaf.NodeType <> 'identifier') then Exit(False);
  if (N.NodeType = 'identifier') and not InWithBody(N) then
  begin
    if SameText(AProof.Txt(N), 'Result') and AProof.ResultType(N, AType) then Exit(True);
    if DeclaredInRoutine(AProof.Root, AProof.Src, N.StartByte, AProof.Txt(N), AType) then
    begin
      AType:= NormType(AType);
      Exit(AType <> '');
    end;
  end;
  Hits:= nil;
  if AProof.Symbol(Leaf, S) then Hits:= [S]
  else if (AProof.Store <> nil) and (AProof.FileId <> 0) then
  begin
    R:= AProof.Store.FindReferenceAt(AProof.FileId, Integer(Leaf.StartPoint.Row) + 1, TAstParseCache.CharCol(AProof.Path, Leaf.StartPoint));
    if SameText(R.NameText, AProof.Txt(Leaf)) and (R.ExternalTarget <> '') then
      for var Lib: ISymbolStore in GLibraries do Hits:= Hits + Lib.FindSymbolsByQualifiedName(R.ExternalTarget);
  end;
  for S in Hits do
  begin
    var Own: string:= S.Signature;
    if S.Kind in ROUTINE_KINDS then Own:= Caught(Own, '^(?:\(.*\))?\s*:\s*([^;()]+)');
    Own:= NormType(Own);
    if (Own = '') or ((AType <> '') and (AType <> Own)) then Exit(False);
    AType:= Own;
    AKind:= S.Kind;
  end;
  Result:= AType <> '';
end;

{ the type of the value N: a name, a call, an array element; False when it is not known }
function ValueType(var AProof: TProof; const N: TTSNode; out AType: string): Boolean;
var
  Kind  : TSymbolKind;
  Entity: TTSNode    ;
begin
  AType:= '';
  if N.IsNull then Exit(False);
  if N.NodeType = 'exprSubscript' then Exit(AProof.Storage(N, AType) and (AType <> ''));
  if N.NodeType <> 'exprCall' then Exit(Declared(AProof, N, AType, Kind));
  Entity:= N.ChildByField('entity');
  if Declared(AProof, Entity, AType, Kind) then Exit(Kind in ROUTINE_KINDS);
  if (Entity.NodeType = 'identifier') and MatchText(AProof.Txt(Entity), PLAIN_TYPES) then { a cast }
  begin
    AType:= LowerCase(AProof.Txt(Entity));
    Exit(True);
  end;
  if (Entity.NodeType = 'identifier') and MatchText(AProof.Txt(Entity), BOOLEAN_RTL) then AType:= 'boolean'
  else if (Entity.NodeType = 'identifier') and MatchText(AProof.Txt(Entity), INTEGER_RTL) then AType:= 'integer'
  else if (Entity.NodeType = 'identifier') and MatchText(AProof.Txt(Entity), STRING_RTL) then AType:= 'string';
  Result:= AType <> '';
end;

function Inner(const N: TTSNode): TTSNode;
begin
  Result:= N;
  while (not Result.IsNull) and (Result.NodeType = 'exprParens') and (Result.NamedChildCount = 1) do Result:= Result.NamedChild(0);
end;

{ Is N a Boolean for certain, and no Variant: a Variant compares with True by value and does not stop at the first False of an `and`? }
function IsBoolean(var AProof: TProof; const AExpr: TTSNode): Boolean;
var
  N : TTSNode;
  Op: string ;
  Ty: string ;
begin
  N:= Inner(AExpr);
  if N.IsNull then Exit(False);
  if MatchStr(N.NodeType, ['kTrue', 'kFalse']) then Exit(True);
  if N.NodeType = 'exprUnary' then Exit((N.ChildByField('operator').NodeType = 'kNot') and IsBoolean(AProof, N.ChildByField('operand')));
  if N.NodeType = 'exprBinary' then
  begin
    Op:= N.ChildByField('operator').NodeType;
    if MatchStr(Op, ['kAnd', 'kOr', 'kXor']) then Exit(IsBoolean(AProof, N.ChildByField('lhs')) and IsBoolean(AProof, N.ChildByField('rhs')));
    Exit(MatchStr(Op, ['kEq', 'kNeq', 'kLt', 'kLte', 'kGt', 'kGte', 'kIn', 'kIs']));
  end;
  Result:= ValueType(AProof, N, Ty) and MatchStr(BaseOf(AProof, Ty), ['boolean', 'bytebool', 'wordbool', 'longbool']);
end;

{ Is N a value whose type is known and no Variant? }
function IsNoVariant(var AProof: TProof; const AExpr: TTSNode): Boolean;
var
  N : TTSNode;
  Ty: string ;
begin
  N:= Inner(AExpr);
  if N.IsNull then Exit(False);
  if MatchStr(N.NodeType, ['literalNumber', 'literalString', 'literalChar', 'kNil', 'exprBrackets']) or IsBoolean(AProof, N) then Exit(True);
  if N.NodeType = 'exprUnary' then Exit(IsNoVariant(AProof, N.ChildByField('operand')));
  if N.NodeType = 'exprBinary' then Exit(IsNoVariant(AProof, N.ChildByField('lhs')) and IsNoVariant(AProof, N.ChildByField('rhs')));
  if not ValueType(AProof, N, Ty) then Exit(False);
  Ty:= BaseOf(AProof, Ty);
  Result:= (Ty <> '') and not MatchStr(Ty, VARIANT_TYPES);
end;

{ Is each comparison in the condition N one of which the opposite can be written? A comparison with NaN is False and its negation True,
  but dcc64 compiles `not (D > 1)` as `D <= 1`, which is False for NaN too. }
function Negates(var AProof: TProof; const AExpr: TTSNode): Boolean;  // dl:ok too-many-exit-points@a5d3 -- REVIEWED 2026-12-25 CLAIMS27-B: one guard clause per node kind
var
  N, Side: TTSNode;
  Ty     : string ;
begin
  N:= Inner(AExpr);
  if N.IsNull then Exit(False);
  if N.NodeType = 'exprUnary' then Exit(Negates(AProof, N.ChildByField('operand')));
  if (N.NodeType <> 'exprBinary') or MatchStr(N.ChildByField('operator').NodeType, ['kIn', 'kIs']) then Exit(True);
  if MatchStr(N.ChildByField('operator').NodeType, ['kAnd', 'kOr', 'kXor']) then
    Exit(Negates(AProof, N.ChildByField('lhs')) and Negates(AProof, N.ChildByField('rhs')));
  for var F: string in ['lhs', 'rhs'] do
  begin
    Side:= Inner(N.ChildByField(F));
    if Side.IsNull then Exit(False);
    if MatchStr(Side.NodeType, ['literalNumber', 'literalString', 'literalChar', 'kNil', 'kTrue', 'kFalse', 'exprBrackets']) then Continue;
    if IsBoolean(AProof, Side) then
    begin
      if not Negates(AProof, Side) then Exit(False);
      Continue;
    end;
    if not ValueType(AProof, Side, Ty) then Exit(False);
    Ty:= BaseOf(AProof, Ty);
    if (Ty = '') or MatchStr(Ty, FLOAT_TYPES) or MatchStr(Ty, VARIANT_TYPES) or (Ty = 'record') then Exit(False);
  end;
  Result:= True;
end;

{ Can evaluating N, which runs no code, still raise: a nil object, a bad index, a division, an overflow? }
function CanRaise(var AProof: TProof; const N: TTSNode): Boolean;  // dl:ok too-many-exit-points@d822 -- REVIEWED 2026-12-25 CLAIMS27-B: one guard clause per node kind
var
  Ty  : string     ;
  Kind: TSymbolKind;
begin
  if N.IsNull then Exit(False);
  if MatchStr(N.NodeType, ['identifier', 'literalNumber', 'literalString', 'literalChar', 'comment']) then Exit(False);
  if N.NodeType = 'exprDot' then
  begin
    if AProof.Qualifier(N.ChildByField('lhs')) or SameText(AProof.Txt(N.ChildByField('lhs')), 'Self') then Exit(False);
    Exit(CanRaise(AProof, N.ChildByField('lhs')) or not Declared(AProof, N.ChildByField('lhs'), Ty, Kind) or (BaseOf(AProof, Ty) <> 'record'));
  end;
  if N.NodeType = 'exprCall' then
  begin
    if not (MatchText(AProof.Txt(N.ChildByField('entity')), INTEGER_RTL) or MatchText(AProof.Txt(N.ChildByField('entity')), BOOLEAN_RTL)) then Exit(True);
    Exit(CanRaise(AProof, N.ChildByField('args')));
  end;
  if (N.NodeType = 'exprBinary') and MatchStr(N.ChildByField('operator').NodeType, ['kAdd', 'kSub', 'kMul', 'kDiv', 'kMod', 'kFdiv']) then
    Exit(not (ValueType(AProof, Inner(N.ChildByField('lhs')), Ty) and (BaseOf(AProof, Ty) = 'string')));
  if (N.NamedChildCount > 0) and not MatchStr(N.NodeType, ['exprBinary', 'exprUnary', 'exprParens', 'exprBrackets', 'exprArgs', 'range']) then Exit(True);
  for var I: Integer:= 0 to N.NamedChildCount - 1 do
    if CanRaise(AProof, N.NamedChild(I)) then Exit(True);
  Result:= False;
end;

{ a whole number of a type up to Int64, read without code }
function IsPlainWhole(var AProof: TProof; const AExpr: TTSNode): Boolean;
var
  N : TTSNode;
  Ty: string ;
begin
  N:= Inner(AExpr);
  if N.IsNull then Exit(False);
  if (N.NodeType = 'exprUnary') and (N.ChildByField('operator').NodeType = 'kSub') then N:= N.ChildByField('operand');
  if N.NodeType = 'literalNumber' then Exit(TRegEx.IsMatch(AProof.Txt(N), '^(\$[0-9A-Fa-f_]+|[0-9_]+)$'));
  Result:= AProof.Storage(N, Ty, True) and MatchStr(BaseOf(AProof, Ty), WHOLE_TYPES);
end;

{ Does the class AClass, or an ancestor of it, declare a method Free of its own? True too when the class is not known. }
function DeclaresFree(const AProof: TProof; const AClass: string; ADepth: Integer = 0): Boolean;  // dl:ok too-many-exit-points@246f -- REVIEWED 2026-12-25 CLAIMS27-B: the first answer ends the walk
var
  Hits: TArray<TSymbol>;
begin
  var Known: Boolean:= False;
  if MatchText(AClass, ['tobject', 'system.tobject']) then Exit(False);
  if ADepth > MAX_TYPE_DEPTH + MAX_TYPE_DEPTH then Exit(True);
  var Leaf: string:= TRegEx.Replace(TRegEx.Replace(NormType(AClass), '<.*$', ''), '^.*\.', '');
  var Stores: TArray<ISymbolStore>:= GLibraries;
  if AProof.Store <> nil then Stores:= [AProof.Store] + Stores;
  for var St: ISymbolStore in Stores do
  begin
    Hits:= St.FindSymbolsByNameOfKinds(Leaf, [skClass, skForm]);
    if Hits = nil then Continue;
    for var S: TSymbol in Hits do
    begin
      if St.FindChildSymbolByName(S.Id, 'Free').Id <> 0 then Exit(True);
      for var A: TTypeAncestor in St.GetTransitiveAncestors(S.Id) do
        if A.SymbolId <> 0 then
        begin
          if (not SameText(A.Name, 'TObject')) and (St.FindChildSymbolByName(A.SymbolId, 'Free').Id <> 0) then Exit(True);
        end
        else if (not TRegEx.IsMatch(A.Name, '^I[A-Z]')) and DeclaresFree(AProof, A.Name, ADepth + 1) then Exit(True);  // dl:ok regex-created-in-loop@986d -- REVIEWED 2026-12-25 INT28: one short pattern on a few names of one routine or unit; TRegEx keeps the pattern beside its use
    end;
    if (St <> AProof.Store) or (InReach(St, AProof.FileId, Hits) <> nil) then Exit(False);
    Known:= True;  { nothing found here, but it may be the class of the library }
  end;
  Result:= not Known;
end;

function MayHaveOwnFree(const AProof: TProof; const AClass: string): Boolean;
begin
  Result:= DeclaresFree(AProof, AClass) or HelperMayHaveFree(AProof.Store, AProof.FileId, GLibraries);
end;

{ the node of kind AKind over exactly the finding's span, else the innermost one that starts there }
function SpanNode(const AProof: TProof; const AFinding: TLintFinding; const AKind: string): TTSNode;
var
  Cur: TTSNode;
begin
  Result:= NodeOfFinding(AProof, AFinding, AKind);
  Cur:= Result;
  while (not Cur.IsNull) and (not Result.IsNull) and (Cur.StartByte = Result.StartByte) do
  begin
    if (Cur.NodeType = AKind) and (Integer(Cur.EndPoint.Row) + 1 = AFinding.EndLine)
      and (TAstParseCache.CharCol(AProof.Path, Cur.EndPoint) = AFinding.EndCol) then Exit(Cur);
    Cur:= Cur.Parent;
  end;
end;

{ `X = nil` as `Assigned(X)`: X is a variable, a field, a parameter or an array element (Assigned takes no function result: E2036), and its type is no routine type, whose bare name would call it }
function NilTestIsAssigned(var AProof: TProof; const AFinding: TLintFinding): Boolean;
var
  X   : TTSNode    ;
  Ty  : string     ;
  Kind: TSymbolKind;
begin
  X:= SpanNode(AProof, AFinding, 'exprBinary').ChildByField('lhs');
  if X.IsNull then Exit(False);
  Result:= if X.NodeType = 'exprSubscript' then AProof.Storage(X, Ty) else Declared(AProof, X, Ty, Kind) and (Kind in VARIABLE_KINDS);
  Result:= Result and MatchStr(BaseOf(AProof, Ty), NIL_TYPES);
  if Result and not IsRtlName(AProof.Store, AProof.FileId, GLibraries, RTL_ASSIGNED, ROUTINE_KINDS) then Result:= AProof.Fail(OWN_ASSIGNED);
end;

{ `if Assigned(X) then X.Free` as `X.Free`: X is a variable of a class whose Free is TObject's, which tests nil }
function FreeTestsNil(var AProof: TProof; const AFinding: TLintFinding): Boolean;
var
  N, X: TTSNode    ;
  Ty  : string     ;
  Kind: TSymbolKind;
begin
  N:= NodeOfFinding(AProof, AFinding, 'if');
  if N.IsNull then Exit(False);
  X:= Inner(N.ChildByField('condition'));
  if X.IsNull then Exit(False);
  X:= if X.NodeType = 'exprCall' then X.ChildByField('args').NamedChild(0) else X.ChildByField('lhs');
  if not (Declared(AProof, X, Ty, Kind) and (Kind in VARIABLE_KINDS) and MatchStr(BaseOf(AProof, Ty), [BASE_CLASS, 'tobject'])) then Exit(False);
  if not IsRtlName(AProof.Store, AProof.FileId, GLibraries, RTL_ASSIGNED, ROUTINE_KINDS) then Exit(AProof.Fail(OWN_ASSIGNED));
  if ContainsText(AProof.Txt(N.ChildByField('then')), RTL_FREE_AND_NIL) then
    Exit(IsRtlName(AProof.Store, AProof.FileId, GLibraries, RTL_FREE_AND_NIL, ROUTINE_KINDS) or AProof.Fail('a used unit may declare a FreeAndNil of its own'));
  Result:= not MayHaveOwnFree(AProof, Ty) or AProof.Fail('the class or a class helper may have a Free of its own, which also runs for nil');
end;

{ `if C then X:= A else X:= B` as one if-expression: the two arms are first brought to one type, which only a Variant, a record with
  operators or an interface (a hidden variable holds it to the end of the routine) can tell }
function ArmsKeepValue(var AProof: TProof; const AFinding: TLintFinding): Boolean;
var
  N, A, B: TTSNode;
  Ty     : string ;
begin
  N:= NodeOfFinding(AProof, AFinding, 'ifElse');
  if N.IsNull then Exit(not SpanNode(AProof, AFinding, 'assignment').IsNull); { IfThen of two literals: they already have one type }
  A:= FirstStatement(N.ChildByField('then'));
  B:= FirstStatement(N.ChildByField('else'));
  if A.IsNull or B.IsNull or (A.NodeType <> 'assignment') or (B.NodeType <> 'assignment') then Exit(False);
  if (A.ChildByField('rhs').NodeType = B.ChildByField('rhs').NodeType)
    and MatchStr(A.ChildByField('rhs').NodeType, ['literalString', 'kTrue', 'kFalse']) then Exit(True);
  if not ValueType(AProof, A.ChildByField('lhs'), Ty) then Exit(False);
  if BaseOf(AProof, Ty) = 'record' then Exit(AProof.UseOf(Ty) = tuPlain);
  Ty:= BaseOf(AProof, Ty);
  Result:= not (MatchStr(Ty, ['', 'interface', BASE_ROUTINE]) or MatchStr(Ty, VARIANT_TYPES));
end;

{ the stores of the write-only local at the finding, which the fix deletes, cannot raise }
function DeadStoresCannotRaise(var AProof: TProof; const AFinding: TLintFinding): Boolean;
var
  Hits: TArray<TTSNode>;
  Def : TTSNode        ;
begin
  Def:= NodeOfFinding(AProof, AFinding, 'identifier');
  if Def.IsNull then Exit(False);
  var Nm: string:= AProof.Txt(Def);
  while (not Def.IsNull) and (Def.NodeType <> 'defProc') do Def:= Def.Parent;
  if Def.IsNull then Exit(False);
  Hits:= nil;
  CollectName(AProof, Def, Nm, Hits);
  for var N: TTSNode in Hits do
    if (N.Parent.NodeType = 'assignment') and CanRaise(AProof, N.Parent.ChildByField('rhs')) then Exit(False);
  Result:= True;
end;

{ `not (A = B)` as `A <> B`: NullEqualityRule can make both comparisons False for a Null Variant }
function NoVariantCompared(var AProof: TProof; const AFinding: TLintFinding): Boolean;
var
  N: TTSNode;
begin
  N:= SpanNode(AProof, AFinding, 'exprUnary');
  if N.IsNull then Exit(False);
  N:= Inner(N.ChildByField('operand'));
  if N.IsNull or (N.NodeType <> 'exprBinary') then Exit(False);
  Result:= (N.ChildByField('operator').NodeType = 'kIn')
    or (IsNoVariant(AProof, N.ChildByField('lhs')) and IsNoVariant(AProof, N.ChildByField('rhs')));
end;

{ `if A then if B then S` as `if (A) and (B) then S`: B stays unread when A is False }
function CollapsedIfStopsEarly(var AProof: TProof; const AFinding: TLintFinding): Boolean;
var
  N, Second: TTSNode;
begin
  N:= NodeOfFinding(AProof, AFinding, 'if');
  if N.IsNull then Exit(False);
  Second:= FirstStatement(N.ChildByField('then'));
  Result:= (not Second.IsNull) and IsBoolean(AProof, N.ChildByField('condition')) and IsBoolean(AProof, Second.ChildByField('condition'))
    and not TRegEx.IsMatch(TEncoding.UTF8.GetString(AProof.Src), '\{\$(B\+|BOOLEVAL\s+ON)', [roIgnoreCase]);
end;

{ `if C then X:= True else X:= False` as `X:= C` }
function ConditionIsTheValue(var AProof: TProof; const AFinding: TLintFinding): Boolean;
var
  N, X: TTSNode;
  Ty  : string ;
begin
  N:= NodeOfFinding(AProof, AFinding, 'ifElse');
  if N.IsNull then N:= NodeOfFinding(AProof, AFinding, 'if');
  if N.IsNull or not IsBoolean(AProof, N.ChildByField('condition')) then Exit(False);
  { a branch that sets False first: the fix writes the opposite of the condition }
  if TRegEx.IsMatch(AProof.Txt(N.ChildByField('then')), '\bFalse\b', [roIgnoreCase]) and not Negates(AProof, N.ChildByField('condition')) then Exit(False);
  if not SameText(AFinding.RuleId, 'boolean-assign-if') then Exit(True);
  X:= FirstStatement(N.ChildByField('then'));
  if X.IsNull or (X.NodeType <> 'assignment') then Exit(False);
  X:= X.ChildByField('lhs');
  { the target is read before or after the condition: only a name, or a condition without code, cannot tell }
  Result:= (X.NodeType = 'identifier') or (AProof.Storage(X, Ty) and AProof.Expr(N.ChildByField('condition')));
end;

function RangeIsPlainWhole(var AProof: TProof; const AFinding: TLintFinding): Boolean;
var
  N, Side: TTSNode;
begin
  N:= SpanNode(AProof, AFinding, 'exprBinary');
  Result:= not N.IsNull;
  for var F: string in ['lhs', 'rhs'] do
    if Result then
    begin
      Side:= Inner(N.ChildByField(F));
      Result:= (not Side.IsNull) and (Side.NodeType = 'exprBinary') and IsPlainWhole(AProof, Side.ChildByField('lhs'))
        and IsPlainWhole(AProof, Side.ChildByField('rhs'));
    end;
end;

{ The question of one rule; True when its rewrite is proved to give the same result for every input. }
function Keeps(var AProof: TProof; const AFinding: TLintFinding): Boolean;  // dl:ok too-many-exit-points@726b, cyclomatic-complexity@2b62 -- REVIEWED 2026-12-25 CLAIMS27-B: one line per rule
var
  Id: string ;
  N : TTSNode;
  Ty: string ;
begin
  Id:= LowerCase(AFinding.RuleId);
  if Id = 'nil-comparison' then Exit(NilTestIsAssigned(AProof, AFinding));
  { svOther: the fixer refuses and says why, also on request }
  if Id = 'explicit-default-property-reference' then Exit(DefaultIndexVerdict(AProof, AFinding) <> svNotProved);
  if Id = 'negated-condition-with-else' then Exit(NegationIsBoolean(AProof, AFinding));
  { procedure Foo(); has no fix }
  if Id = 'empty-argument-list' then
    Exit((not NodeOfFinding(AProof, AFinding, 'declArgs').IsNull) or EmptyListMayGo(AProof, SpanNode(AProof, AFinding, 'exprCall')));
  if Id = 'redundant-assigned-free' then Exit(FreeTestsNil(AProof, AFinding));
  if Id = 'ifthen-to-if-expression' then Exit(ArmsKeepValue(AProof, AFinding));
  if Id = 'write-only-local' then Exit(DeadStoresCannotRaise(AProof, AFinding));
  if Id = 'nonminimal-bool' then Exit(NoVariantCompared(AProof, AFinding));
  if Id = 'collapsible-if' then Exit(CollapsedIfStopsEarly(AProof, AFinding));
  if MatchStr(Id, ['boolean-assign-if', 'boolean-result-returned-directly']) then Exit(ConditionIsTheValue(AProof, AFinding));
  if Id = 'manual-inrange' then Exit(RangeIsPlainWhole(AProof, AFinding));
  if Id = 'unused-local' then
  begin
    { a record with the operators Initialize / Finalize runs them although its variable is never named }
    N:= NodeOfFinding(AProof, AFinding, 'identifier');
    while (not N.IsNull) and (N.NodeType <> 'declVar') and (N.NodeType <> 'defProc') do N:= N.Parent;
    if N.IsNull or (N.NodeType <> 'declVar') then Exit(False);
    Ty:= NormType(AProof.Txt(N.ChildByField('type')));
    Exit(MatchStr(Ty, VARIANT_TYPES) or (AProof.UseOf(Ty) in [tuPlain, tuInterface]));
  end;
  if Id = 'boolean-comparison-true' then
  begin
    N:= SpanNode(AProof, AFinding, 'exprBinary');
    Exit((not N.IsNull) and IsBoolean(AProof, N.ChildByField('lhs')) and Negates(AProof, N.ChildByField('lhs')));
  end;
  if Id = 'empty-conditional' then
  begin
    { the finding stands at the empty branch: on its `then` }
    N:= NodeOfFinding(AProof, AFinding, 'kThen');
    N:= if N.IsNull then NodeOfFinding(AProof, AFinding, 'ifElse') else N.Parent;
    Exit((not N.IsNull) and IsBoolean(AProof, N.ChildByField('condition')) and Negates(AProof, N.ChildByField('condition')));
  end;
  if Id = 'identical-then-else' then
  begin
    N:= NodeOfFinding(AProof, AFinding, 'ifElse');
    Exit((not N.IsNull) and not CanRaise(AProof, N.ChildByField('condition')));
  end;
  if MatchStr(Id, ['overwrite-before-read', 'dead-store-before-out-arg', 'self-assignment']) then
  begin
    N:= NodeOfFinding(AProof, AFinding, 'assignment');
    Exit((not N.IsNull) and not CanRaise(AProof, N.ChildByField('lhs')) and not CanRaise(AProof, N.ChildByField('rhs')));
  end;
  if Id = 'ifthen-both-branches' then
  begin
    { two equal arms become one: the condition and the second arm are gone, and an arm with an operator would need parentheses }
    N:= SpanNode(AProof, AFinding, 'exprCall');
    if N.IsNull or (N.ChildByField('args').NamedChildCount < IFTHEN_ARGS) then Exit(False);
    N:= N.ChildByField('args');
    Exit(AProof.Expr(N.NamedChild(0)) and (not CanRaise(AProof, N.NamedChild(0))) and AProof.Storage(N.NamedChild(1), Ty));
  end;
  if Id = 'use-last-element' then
  begin
    N:= SpanNode(AProof, AFinding, 'exprSubscript');
    Exit((not N.IsNull) and AProof.Storage(N.ChildByField('entity'), Ty));
  end;
  if Id = 'identity-op' then
  begin
    N:= SpanNode(AProof, AFinding, 'exprBinary');
    { a smaller or an unsigned type would lose the wider type of the expression }
    Exit((not N.IsNull) and AProof.Storage(N.ChildByField('lhs'), Ty) and MatchStr(BaseOf(AProof, Ty), ['integer', 'longint', 'int32', 'int64']));
  end;
  if Id = 'contains-before-remove' then
  begin
    N:= NodeOfFinding(AProof, AFinding, 'if');
    if N.IsNull then Exit(False);
    N:= N.ChildByField('condition');
    if N.ChildByField('entity').IsNull or (N.ChildByField('args').NamedChildCount <> 1) then Exit(False);
    { the key is read once instead of twice: a property may run code }
    var Key: TTSNode:= N.ChildByField('args').NamedChild(0);
    if (Key.NodeType = 'identifier') and not AProof.Storage(Key, Ty, True) then Exit(False);
    Exit(AProof.Storage(N.ChildByField('entity').ChildByField('lhs'), Ty));
  end;
  if Id = 'deprecated-rtl-function' then
  begin
    N:= NodeOfFinding(AProof, AFinding, 'exprCall');
    { of a PAnsiChar it gives an AnsiString, whose length and overloads differ from a string's }
    Exit((not N.IsNull) and (N.ChildByField('args').NamedChildCount = 1) and ValueType(AProof, N.ChildByField('args').NamedChild(0), Ty)
      and MatchStr(BaseOf(AProof, Ty), ['pchar', 'pwidechar']));
  end;
  if Id = 'uppercase-compare' then
  begin
    N:= NodeOfFinding(AProof, AFinding, 'exprCall');
    { SameText folds A..Z only, as UpperCase does and AnsiUpperCase does not }
    Exit((not N.IsNull) and MatchText(AProof.Txt(N.ChildByField('entity')), ['UpperCase', 'LowerCase']) and (N.ChildByField('args').NamedChildCount = 1));
  end;
  Result:= True;
end;

function ResultMayDiffer(const AFinding: TLintFinding): Boolean;
begin
  Result:= WhyResultMayDiffer(AFinding) <> '';
end;

function WhyResultMayDiffer(const AFinding: TLintFinding): string;
var
  P: TProof;
begin
  Result:= '';
  if not MatchText(AFinding.RuleId, PROVED_PER_SITE) then Exit;
  if P.Open(AFinding.FilePath) and Keeps(P, AFinding) then Exit;
  Result:= if P.Why <> '' then P.Why else 'a type is not known, or the fix would give another result for some value';
end;

function IsProvedPerSite(const ARuleId: string): Boolean;
begin
  Result:= MatchText(ARuleId, PROVED_PER_SITE);
end;

function ElseFollows(ALines: TStrings; AEndLine, AEndCol: Integer): Boolean;
var
  Rest: string ;
  R   : Integer;
begin
  Rest:= Copy(ALines[AEndLine - 1], AEndCol, MaxInt);
  R   := AEndLine;
  repeat
    Rest:= TrimLeft(TRegEx.Replace(Rest, '^\s*(//.*|\{[^}]*\}|\(\*.*?\*\))', ''));  // dl:ok regex-created-in-loop@2eee -- REVIEWED 2026-12-25 CLAIMS27-B: runs per fix, not per line of a project
    if (Rest = '') and (R < ALines.Count) then
    begin
      Rest:= ALines[R];
      Inc(R);
    end
    else if not TRegEx.IsMatch(Rest, '^(//|\{[^}]*\}|\(\*.*?\*\))') then Break;  // dl:ok regex-created-in-loop@8188 -- REVIEWED 2026-12-25 CLAIMS27-B: runs per fix, not per line of a project
  until (Rest = '') and (R >= ALines.Count);
  { a comment that ends on a later line: what follows is not known }
  Result:= TRegEx.IsMatch(Rest, '^(else\b|\{|\(\*)', [roIgnoreCase]);
end;

end.
