unit DRagLint.Index.IndexFacts;

/// <summary>2.6 IDXFACTS26 (index guard tier 3, owner ruling O-FP8): what one routine promises about array indexes and
/// array sizes, read from its body alone, as one short text (column symbol_facts.index_facts). The rule
/// index-possibly-out-of-range reads it of a routine in another unit, and collects it on the fly for a routine of the
/// file it lints, so both answer the same.</summary>
/// <remarks>
/// The text holds entries joined by ';', '' = nothing proven. A slot is `r` (Result) or the 0-based number of a
/// parameter.
///   nr                     noreturn: every call ends in an exception (a `raise` of the body's own statement list, no Exit)
///   size:S=cnt.K           a call that returns leaves Length(S) = parameter K's Count
///   size:S=len.K           .. = Length(parameter K)
///   size:S=n.V             .. = V, a constant
///   pair:S|T               size_pairs: S and T are sized by neighbouring SetLength statements with one size expression
///   least:S=L?K,K&C/T/M/A  idx_result, low side: S is at least L (0 or -1) when each listed parameter is at least 0 and
///                          each listed call (callee C of the same unit, its slot T, least M; the arguments numbered A
///                          are at least 0) keeps its own promise
///   top:S=K                idx_result, high side: S is an index of the array parameter K, or negative
///   idx:K=T / idx:K=.NAME  idx_params: parameter K, never written nor compared, indexes the array parameter T / the
///                          field or unit variable NAME: the caller has to keep it in range
/// Everything fails closed: a `with`, a goto, an asm body, an address taken, an unknown by-reference pass or an
/// unread shape claims nothing. Integer overflow and a variable read before its first write are not modelled.
/// This unit is under src\index: a change to it is an extractor change.
/// </remarks>

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  ;

const
  /// <summary>The slot name of Result.</summary>
  IXF_RESULT = 'r';

type
  /// <summary>How a routine takes the argument at one position.</summary>
  TIndexFactPass = (ifpUnknown, ifpValue, ifpRef);

  /// <summary>Answers how the routine ACallee of the unit being read takes argument APos; ifpUnknown for a name the
  /// unit does not declare, or whose declarations disagree.</summary>
  TIndexFactModes = reference to function(const ACallee: string; APos: Integer): TIndexFactPass;

  /// <summary>Answers whether the lower-case name, no local of the routine, is an array field or unit variable.</summary>
  TIndexFactIsArray = reference to function(const AName: string): Boolean;

  /// <summary>One call a `least` promise stands on.</summary>
  TIndexFactCall = record
    Callee: string;
    Slot  : string;
    Least : Integer;
    Args  : TArray<Integer>;
  end;

  /// <summary>Reads and writes the entries of an index-facts text.</summary>
  /// <remarks>Stateless. A malformed entry reads as absent.</remarks>
  TIndexFactText = class
  strict private
    class function Value(const AFacts, AKey: string; out AValue: string): Boolean; static;
  public
    /// <summary>The routine never returns.</summary>
    /// <param name="AFacts">An index-facts text.</param>
    /// <returns>True for an `nr` entry.</returns>
    class function NoReturn(const AFacts: string): Boolean; static;
    /// <summary>The size a call leaves in a slot.</summary>
    /// <param name="AFacts">An index-facts text.</param>
    /// <param name="ASlot">IXF_RESULT or a parameter number.</param>
    /// <param name="AKind">'cnt', 'len' (AValue is the parameter whose Count / Length it is) or 'n' (AValue is the size).</param>
    /// <param name="AValue">See AKind.</param>
    /// <returns>False when nothing is known.</returns>
    class function Size(const AFacts, ASlot: string; out AKind: string; out AValue: Integer): Boolean; static;
    /// <summary>The slots sized together.</summary>
    /// <param name="AFacts">An index-facts text.</param>
    /// <returns>'S|T' entries joined by ';', '' for none.</returns>
    class function Pairs(const AFacts: string): string; static;
    /// <summary>What a slot is at least, and on which terms.</summary>
    /// <param name="AFacts">An index-facts text.</param>
    /// <param name="ASlot">IXF_RESULT or a parameter number.</param>
    /// <param name="ALeast">The value asked for: the promise must reach it.</param>
    /// <param name="AParams">The parameters that must be at least 0.</param>
    /// <param name="ACalls">The calls whose own promise must hold.</param>
    /// <returns>False when the routine does not promise ALeast.</returns>
    class function Least(const AFacts, ASlot: string; ALeast: Integer; out AParams: TArray<Integer>;
      out ACalls: TArray<TIndexFactCall>): Boolean; static;
    /// <summary>The array parameter a slot is an index of (or negative).</summary>
    /// <param name="AFacts">An index-facts text.</param>
    /// <param name="ASlot">IXF_RESULT or a parameter number.</param>
    /// <returns>The parameter number, -1 for none.</returns>
    class function Top(const AFacts, ASlot: string): Integer; static;
  end;

  /// <summary>One write of a variable, as TLeastProver reads it.</summary>
  TLeastWrite = record
    Kind : (lwAssign, lwInc, lwFor, lwPass, lwBad);
    Node : TTSNode;   { the value written / the step / the for statement / the call }
    Proc : TTSNode;   { the routine the write stands in }
    Pos  : Integer;   { lwPass: the argument number }
  end;

  /// <summary>The names one routine declares and every write of them in it and in the routines nested in it.</summary>
  /// <remarks>Built and owned by TLeastProver.</remarks>
  TLeastScope = class
  public
    Params  : TList<string>;
    Types   : TList<string>;
    ByRef   : TList<Char>;    { ' ' value / const, 'v' var, 'o' out }
    Names   : THashSet<string>;
    Compared: THashSet<string>;
    Writes  : TObjectDictionary<string, TList<TLeastWrite>>;
    Opaque  : Boolean;
    IsFunc  : Boolean;
    ResultType: string;
    constructor Create;
    destructor Destroy; override;
  end;

  /// <summary>Proves that an integer expression of one parsed file is at least a constant, from every write of the
  /// variables it names, whatever the order they run in.</summary>
  /// <remarks>
  /// A greatest fixpoint: a variable met again while it is being proven counts as proven for that bound, which holds
  /// because each accepted write keeps the bound when its inputs do. Order does not matter, so no guard is read; the
  /// price is that a variable that is ever stepped down proves nothing. Descendants say what a parameter and a call
  /// give. Not thread-safe; one instance per file.
  /// </remarks>
  TLeastProver = class abstract
  strict private
    FSrc     : TBytes;
    FScopes  : TObjectDictionary<Cardinal, TLeastScope>;
    FVisiting: TDictionary<string, Integer>;
    FBudget  : Integer;
    procedure Gather(const N, AOwner, ARoot: TTSNode; AScope: TLeastScope);
    procedure Declare(const N: TTSNode; AScope: TLeastScope);
    procedure DeclareInline(const N: TTSNode; AScope: TLeastScope);
    function Shadowed(const AOwner, ARoot: TTSNode; const AName: string): Boolean;
    function CallValue(const AProc, N: TTSNode; ALeast: Integer): Boolean;
    function BinaryValue(const AProc, N: TTSNode; ALeast: Integer): Boolean;
    function WriteAtLeast(const W: TLeastWrite; ALeast: Integer): Boolean;
  protected
    /// <summary>The source text of a node.</summary>
    function Txt(const N: TTSNode): string;
    /// <summary>A lower-case `name` or `name.member`, '' for anything else.</summary>
    function PathOf(const N: TTSNode): string;
    /// <summary>The declarations and writes of a routine; cached.</summary>
    function ScopeOf(const AProc: TTSNode): TLeastScope;
    /// <summary>Every value parameter AIndex of AProc can start with is at least ALeast.</summary>
    function ParamAtLeast(const AProc: TTSNode; AIndex, ALeast: Integer): Boolean; virtual; abstract;
    /// <summary>The call ACall in AProc leaves at least ALeast in a slot (Result, or an argument it takes by reference).</summary>
    function CallAtLeast(const AProc, ACall: TTSNode; const ACallee, ASlot: string; ALeast: Integer): Boolean; virtual; abstract;
    /// <summary>How the callee takes the argument at APos.</summary>
    function ArgPass(const ACallee: string; APos: Integer): TIndexFactPass; virtual; abstract;
    /// <summary>The value of a named constant; False when it is none.</summary>
    function ConstOf(const AName: string; out AValue: Integer): Boolean; virtual;
    /// <summary>Starts a new question: restores the reading budget.</summary>
    procedure Restart;
  public
    /// <summary>Prepares a prover over one file.</summary>
    /// <param name="ASrc">The bytes the tree was parsed from.</param>
    constructor Create(const ASrc: TBytes);
    /// <summary>Frees the cached scopes.</summary>
    destructor Destroy; override;
    /// <summary>E, read in routine AProc, is at least ALeast.</summary>
    /// <param name="AProc">The defProc node E stands in.</param>
    /// <param name="E">An integer expression.</param>
    /// <param name="ALeast">The bound.</param>
    /// <returns>True only when proven.</returns>
    function ExprAtLeast(const AProc, E: TTSNode; ALeast: Integer): Boolean;
    /// <summary>The variable (or local record's member) AName, as AProc sees it, always holds at least ALeast.</summary>
    /// <param name="AProc">The defProc node the name is read in.</param>
    /// <param name="AName">A lower-case name or `record.member` path.</param>
    /// <param name="ALeast">The bound.</param>
    /// <returns>True only when every write is proven.</returns>
    function VarAtLeast(const AProc: TTSNode; const AName: string; ALeast: Integer): Boolean;
  end;

  /// <summary>Collects the index facts of one routine.</summary>
  TIndexFacts = class
  public
    /// <summary>The index-facts text of a routine.</summary>
    /// <param name="AProc">Its defProc node.</param>
    /// <param name="ASrc">The bytes the tree was parsed from.</param>
    /// <param name="AModes">How the routines of the unit take their arguments.</param>
    /// <param name="AIsArray">Which outer names are arrays (idx entries of fields).</param>
    /// <returns>The entries joined by ';', '' when nothing is proven.</returns>
    /// <remarks>Purely syntactic and per routine: no store, no other file.</remarks>
    class function Collect(const AProc: TTSNode; const ASrc: TBytes; const AModes: TIndexFactModes;
      const AIsArray: TIndexFactIsArray): string; static;
    /// <summary>A type text names an array type the facts speak about (open, dynamic or TArray / TBytes).</summary>
    /// <param name="ATypeText">The type as written.</param>
    /// <returns>False for a string and for any other named type.</returns>
    class function IsArrayType(const ATypeText: string): Boolean; static;
  end;

implementation

uses
  System.StrUtils
  ;

const
  PROOF_BUDGET = 1500;    { expressions and variables read for one question }
  MAX_CALLS    = 8;     { calls one `least` entry may stand on }
  WORD_RESULT  = 'result';
  NEGATIVE     = -1;
  INT_TYPES: array[0..7] of string = ('integer', 'longint', 'int64', 'nativeint', 'smallint', 'shortint', 'int32', 'fixedint');
  INT_CASTS: array[0..3] of string = ('integer', 'longint', 'int64', 'nativeint');
  { calls that never change an argument }
  READERS: array[0..23] of string = ('length', 'high', 'low', 'ord', 'exit', 'inttostr', 'format', 'copy', 'add', 'push', 'enqueue',
    'min', 'max', 'abs', 'odd', 'pred', 'succ', 'assert', 'inrange', 'ensurerange', 'chr', 'sizeof', 'pos', 'inttohex');
  COMPARE_OPS: array[0..6] of string = ('kLt', 'kGt', 'kLte', 'kGte', 'kEq', 'kNeq', 'kIn');
  LEAVERS: array[0..3] of string = ('abort', 'halt', 'runerror', 'raiselastoserror');

function IsTrivia(const N: TTSNode): Boolean;
begin
  Result:= N.IsNull or MatchStr(N.NodeType, ['comment', 'pp', 'kBegin', 'kEnd', ';']);
end;

function Unwrapped(const N: TTSNode): TTSNode;
begin
  Result:= N;
  while (not Result.IsNull) and (Result.NodeType = 'exprParens') and (Result.NamedChildCount = 1) do Result:= Result.NamedChild(0);
end;

function OperatorOf(const N: TTSNode): string;
begin
  var O: TTSNode:= N.ChildByField('operator');
  Result:= if O.IsNull then '' else O.NodeType;
end;

function SrcText(const N: TTSNode; const ASrc: TBytes): string;
begin
  if N.IsNull or (Integer(N.EndByte) > Length(ASrc)) or (N.EndByte <= N.StartByte) then Exit('');
  Result:= TEncoding.UTF8.GetString(ASrc, Integer(N.StartByte), Integer(N.EndByte - N.StartByte));
end;

function ParseInts(const AText: string): TArray<Integer>;
begin
  Result:= nil;
  if AText = '' then Exit;
  for var S: string in AText.Split([',']) do Result:= Result + [StrToIntDef(S, MaxInt)];
end;

function JoinInts(const AValues: TArray<Integer>): string;
begin
  Result:= '';
  for var V: Integer in AValues do Result:= Result + (if Result = '' then '' else ',') + IntToStr(V);  // dl:ok concat-in-loop -- REVIEWED 2026-12-24 IDXFACTS26: a handful of parameter numbers
end;

{ ---- TIndexFactText ---- }

class function TIndexFactText.Value(const AFacts, AKey: string; out AValue: string): Boolean;
begin
  AValue:= '';
  for var E: string in AFacts.Split([';']) do
    if StartsStr(AKey, E) then
    begin
      AValue:= Copy(E, Length(AKey) + 1, MaxInt);
      Exit(True);
    end;
  Result:= False;
end;

class function TIndexFactText.NoReturn(const AFacts: string): Boolean;
begin
  Result:= MatchStr('nr', AFacts.Split([';']));
end;

class function TIndexFactText.Size(const AFacts, ASlot: string; out AKind: string; out AValue: Integer): Boolean;
var
  V: string;
begin
  AKind:= '';
  AValue:= 0;
  if not Value(AFacts, 'size:' + ASlot + '=', V) then Exit(False);
  AKind:= Copy(V, 1, Pos('.', V) - 1);
  Result:= (AKind <> '') and TryStrToInt(Copy(V, Pos('.', V) + 1, MaxInt), AValue);
end;

class function TIndexFactText.Pairs(const AFacts: string): string;
begin
  Result:= '';
  for var E: string in AFacts.Split([';']) do
    if StartsStr('pair:', E) then Result:= Result + (if Result = '' then '' else ';') + Copy(E, Length('pair:') + 1, MaxInt);  // dl:ok concat-in-loop -- REVIEWED 2026-12-24 IDXFACTS26: a handful of slots
end;

class function TIndexFactText.Least(const AFacts, ASlot: string; ALeast: Integer; out AParams: TArray<Integer>;
  out ACalls: TArray<TIndexFactCall>): Boolean;
const
  CALL_PARTS = 4;
var
  V, Terms: string;
  Bound: Integer;
begin
  AParams:= nil;
  ACalls:= nil;
  { the 0 entry comes first: it also answers a lower bound, on terms that may be stricter }
  for var L: Integer in [NEGATIVE, 0] do
  begin
    if (L < ALeast) or not Value(AFacts, Format('least:%s=%d', [ASlot, L]), V) then Continue;
    Bound:= Pos('?', V);
    if Bound <> 1 then Continue;
    Terms:= Copy(V, Bound + 1, MaxInt);
    var Parts: TArray<string>:= Terms.Split(['&']);
    if Length(Parts) = 0 then Exit(True);
    AParams:= ParseInts(Parts[0]);
    for var I: Integer:= 1 to High(Parts) do
    begin
      var P: TArray<string>:= Parts[I].Split(['/']);
      if Length(P) <> CALL_PARTS then Exit(False);
      var C: TIndexFactCall;
      C.Callee:= P[0];
      C.Slot  := P[1];
      C.Least := StrToIntDef(P[2], MaxInt);
      C.Args  := ParseInts(P[3]);
      ACalls:= ACalls + [C];
    end;
    Exit(True);
  end;
  Result:= False;
end;

class function TIndexFactText.Top(const AFacts, ASlot: string): Integer;
var
  V: string;
begin
  Result:= if Value(AFacts, 'top:' + ASlot + '=', V) then StrToIntDef(V, NEGATIVE) else NEGATIVE;
end;

{ ---- TLeastScope ---- }

constructor TLeastScope.Create;
begin
  inherited Create;
  Params  := TList<string>.Create;
  Types   := TList<string>.Create;
  ByRef   := TList<Char>.Create;
  Names   := THashSet<string>.Create;
  Compared:= THashSet<string>.Create;
  Writes  := TObjectDictionary<string, TList<TLeastWrite>>.Create([doOwnsValues]);
end;

destructor TLeastScope.Destroy;
begin
  Writes.Free;
  Compared.Free;
  Names.Free;
  ByRef.Free;
  Types.Free;
  Params.Free;
  inherited Destroy;
end;

{ ---- TLeastProver ---- }

constructor TLeastProver.Create(const ASrc: TBytes);
begin
  inherited Create;
  FSrc     := ASrc;
  FScopes  := TObjectDictionary<Cardinal, TLeastScope>.Create([doOwnsValues]);
  FVisiting:= TDictionary<string, Integer>.Create;
  FBudget  := PROOF_BUDGET;
end;

destructor TLeastProver.Destroy;
begin
  FVisiting.Free;
  FScopes.Free;
  inherited Destroy;
end;

procedure TLeastProver.Restart;
begin
  FBudget:= PROOF_BUDGET;
  FVisiting.Clear;
end;

function TLeastProver.ConstOf(const AName: string; out AValue: Integer): Boolean;
begin
  AValue:= 0;
  Result:= False;
end;

function TLeastProver.Txt(const N: TTSNode): string;
begin
  Result:= SrcText(N, FSrc);
end;

function TLeastProver.PathOf(const N: TTSNode): string;
var
  U, L, R: TTSNode;
begin
  Result:= '';
  U:= Unwrapped(N);
  if U.IsNull then Exit;
  if U.NodeType = 'identifier' then Exit(LowerCase(Txt(U)));
  if U.NodeType <> 'exprDot' then Exit;
  L:= U.ChildByField('lhs');
  R:= U.ChildByField('rhs');
  if (not L.IsNull) and (not R.IsNull) and (L.NodeType = 'identifier') and (R.NodeType = 'identifier') then
    Result:= LowerCase(Txt(L)) + '.' + LowerCase(Txt(R));
end;

{ The names a declaration node (declArg / declVar / declConst) holds. }
procedure TLeastProver.Declare(const N: TTSNode; AScope: TLeastScope);
var
  T, Dv, C: TTSNode;
  Mode: Char;
begin
  if N.IsNull then Exit;
  if MatchStr(N.NodeType, ['defProc', 'lambda']) then Exit;
  if MatchStr(N.NodeType, ['declArg', 'declVar', 'declConst']) then
  begin
    T := N.ChildByField('type');
    Dv:= N.ChildByField('defaultValue');
    Mode:= ' ';
    for var I: Integer:= 0 to N.ChildCount - 1 do
      if N.Child(I).NodeType = 'kVar' then Mode:= 'v'
      else if N.Child(I).NodeType = 'kOut' then Mode:= 'o';
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
    begin
      C:= N.NamedChild(I);
      if (C.NodeType <> 'identifier') or (C = T) or (C = Dv) then Continue;
      if (not T.IsNull) and (C.StartByte > T.StartByte) then Continue;
      AScope.Names.Add(LowerCase(Txt(C)));
      if N.NodeType <> 'declArg' then Continue;
      AScope.Params.Add(LowerCase(Txt(C)));
      AScope.Types.Add(LowerCase(Trim(Txt(T))));
      AScope.ByRef.Add(Mode);
    end;
    Exit;
  end;
  for var I: Integer:= 0 to N.ChildCount - 1 do Declare(N.Child(I), AScope);
end;

procedure TLeastProver.DeclareInline(const N: TTSNode; AScope: TLeastScope);
begin
  if N.IsNull or MatchStr(N.NodeType, ['defProc', 'lambda']) then Exit;
  if MatchStr(N.NodeType, ['varDef', 'varAssignDef', 'constInline']) then
    for var I: Integer:= 0 to N.ChildCount - 1 do
      if N.Child(I).NodeType = 'identifier' then
      begin
        AScope.Names.Add(LowerCase(Txt(N.Child(I))));
        Break;
      end;
  for var I: Integer:= 0 to N.ChildCount - 1 do DeclareInline(N.Child(I), AScope);
end;

function TLeastProver.ScopeOf(const AProc: TTSNode): TLeastScope;
var
  Head, TypeN: TTSNode;
begin
  if FScopes.TryGetValue(AProc.StartByte, Result) then Exit;
  Result:= TLeastScope.Create;
  FScopes.Add(AProc.StartByte, Result);
  Head:= AProc.ChildByField('header');
  Declare(Head, Result);
  TypeN:= Head.ChildByField('type');
  Result.IsFunc:= not TypeN.IsNull;
  Result.ResultType:= LowerCase(Trim(Txt(TypeN)));
  if Result.IsFunc then Result.Names.Add(WORD_RESULT);
  for var I: Integer:= 0 to AProc.ChildCount - 1 do
    if MatchStr(AProc.Child(I).NodeType, ['declVars', 'declConsts']) then Declare(AProc.Child(I), Result);
  DeclareInline(AProc.ChildByField('body'), Result);
  for var I: Integer:= 0 to AProc.ChildCount - 1 do
    if not (AProc.Child(I) = Head) then Gather(AProc.Child(I), AProc, AProc, Result);
end;

{ A routine between AOwner and ARoot (ARoot excluded) declares AName itself. }
function TLeastProver.Shadowed(const AOwner, ARoot: TTSNode; const AName: string): Boolean;
var
  P: TTSNode;
begin
  P:= AOwner;
  while (not P.IsNull) and (P.StartByte <> ARoot.StartByte) do
  begin
    if (P.NodeType = 'defProc') and ScopeOf(P).Names.Contains(AName) then Exit(True);
    P:= P.Parent;
  end;
  Result:= False;
end;

{ Files every write under the name it writes. AOwner: the innermost routine around N; null inside a lambda, whose
  writes are not read. }
procedure TLeastProver.Gather(const N, AOwner, ARoot: TTSNode; AScope: TLeastScope);
var
  T, Fn, Path: string;
  Args, Ent, Owner: TTSNode;

  procedure Put(const AName: string; AKind: Integer; const ANode: TTSNode; APos: Integer = 0);
  var
    L: TList<TLeastWrite>;
    W: TLeastWrite;
    Root: string;
  begin
    if AName = '' then Exit;
    Root:= AName.Split(['.'])[0];
    if not Owner.IsNull and Shadowed(Owner, ARoot, Root) then Exit;
    if not AScope.Names.Contains(Root) then Exit;
    if not AScope.Writes.TryGetValue(AName, L) then
    begin
      L:= TList<TLeastWrite>.Create;
      AScope.Writes.Add(AName, L);
    end;
    case AKind of
      0: W.Kind:= lwAssign;
      1: W.Kind:= lwInc;
      2: W.Kind:= lwFor;
      3: W.Kind:= lwPass;
    else
      W.Kind:= lwBad;
    end;
    if Owner.IsNull then W.Kind:= lwBad;
    W.Node:= ANode;
    W.Proc:= Owner;
    W.Pos := APos;
    L.Add(W);
  end;

  { the names a comparison tests: identifiers outside a subscript }
  procedure NoteCompared(const C: TTSNode);
  begin
    if C.IsNull or (C.NodeType = 'exprSubscript') then Exit;
    if C.NodeType = 'identifier' then AScope.Compared.Add(LowerCase(Txt(C)));
    for var I: Integer:= 0 to C.ChildCount - 1 do NoteCompared(C.Child(I));
  end;

begin
  if N.IsNull then Exit;
  Owner:= AOwner;
  T:= N.NodeType;
  if (T = 'with') or (T = 'goto') or (T = 'label') or StartsText('asm', T) then AScope.Opaque:= True;
  if T = 'lambda' then Owner:= Default(TTSNode)
  else if (T = 'defProc') and not Owner.IsNull then Owner:= N
  else if T = 'assignment' then
  begin
    var Lhs: TTSNode:= N.ChildByField('lhs');
    if (not Lhs.IsNull) and (Lhs.NodeType = 'varAssignDef') then
    begin
      for var I: Integer:= Lhs.ChildCount - 1 downto 0 do
        if Lhs.Child(I).NodeType = 'identifier' then Path:= LowerCase(Txt(Lhs.Child(I)));
    end
    else Path:= PathOf(Lhs);
    { the function's own name on the left is its Result }
    if (not Owner.IsNull) and (Path <> '') and ScopeOf(Owner).IsFunc
      and SameText(Path, Copy(Txt(Owner.ChildByField('header').ChildByField('name')), LastDelimiter('.', Txt(Owner.ChildByField('header').ChildByField('name'))) + 1, MaxInt)) then
      Path:= WORD_RESULT;
    Put(Path, 0, N.ChildByField('rhs'));
  end
  else if T = 'for' then
  begin
    var St: TTSNode:= N.ChildByField('start');
    var L: TTSNode:= St.ChildByField('lhs');
    if (not L.IsNull) and (L.NodeType = 'varAssignDef') then
    begin
      for var I: Integer:= L.ChildCount - 1 downto 0 do
        if L.Child(I).NodeType = 'identifier' then Path:= LowerCase(Txt(L.Child(I)));
    end
    else Path:= PathOf(L);
    Put(Path, 2, N);
    { the start assignment is the loop's own }
    Gather(St.ChildByField('rhs'), Owner, ARoot, AScope);
    for var I: Integer:= 0 to N.ChildCount - 1 do
      if not (N.Child(I) = St) then Gather(N.Child(I), Owner, ARoot, AScope);
    Exit;
  end
  else if T = 'foreach' then
  begin
    var It: TTSNode:= N.ChildByField('iterator');
    if not It.IsNull then
    begin
      if It.NodeType = 'identifier' then Path:= LowerCase(Txt(It))
      else
        for var I: Integer:= It.ChildCount - 1 downto 0 do
          if It.Child(I).NodeType = 'identifier' then Path:= LowerCase(Txt(It.Child(I)));
      Put(Path, 4, N);
    end;
  end
  else if (T = 'exprUnary') and (OperatorOf(N) = 'kAt') then
  begin
    Path:= PathOf(N.ChildByField('operand'));
    if Path <> '' then
    begin
      Put(Path, 4, N);
      Put(Path.Split(['.'])[0], 4, N);
    end;
  end
  else if (T = 'exprBinary') and MatchStr(OperatorOf(N), COMPARE_OPS) then NoteCompared(N)
  else if T = 'exprCall' then
  begin
    Ent := N.ChildByField('entity');
    Args:= N.ChildByField('args');
    Fn:= LowerCase(Trim(Txt(Ent)));
    if (not Ent.IsNull) and (Ent.NodeType = 'exprDot') then
    begin
      Put(PathOf(Ent.ChildByField('lhs')), 4, N);
      Fn:= Copy(Fn, LastDelimiter('.', Fn) + 1, MaxInt);
    end;
    if MatchStr(Fn, ['inrange', 'ensurerange', 'assert']) then NoteCompared(Args);
    if (not Args.IsNull) and (Args.NamedChildCount > 0) then
    begin
      if Fn = 'inc' then
        Put(PathOf(Args.NamedChild(0)), 1, if Args.NamedChildCount > 1 then Args.NamedChild(1) else Default(TTSNode))
      else if Fn = 'dec' then Put(PathOf(Args.NamedChild(0)), 4, N)
      else if (Fn = 'exit') and (not Owner.IsNull) and ScopeOf(Owner).IsFunc then Put(WORD_RESULT, 0, Args.NamedChild(0))
      else if not MatchStr(Fn, READERS) then
        for var I: Integer:= 0 to Args.NamedChildCount - 1 do Put(PathOf(Args.NamedChild(I)), 3, N, I);
    end;
  end;
  for var I: Integer:= 0 to N.ChildCount - 1 do Gather(N.Child(I), Owner, ARoot, AScope);
end;

function TLeastProver.WriteAtLeast(const W: TLeastWrite; ALeast: Integer): Boolean;
var
  Fn: string;
begin
  case W.Kind of
    lwAssign: Result:= ExprAtLeast(W.Proc, W.Node, ALeast);
    lwInc   : Result:= W.Node.IsNull or ExprAtLeast(W.Proc, W.Node, 0);
    lwFor   :
    begin
      var Down: Boolean:= False;
      for var I: Integer:= 0 to W.Node.ChildCount - 1 do
        if W.Node.Child(I).NodeType = 'kDownto' then Down:= True;
      Result:= ExprAtLeast(W.Proc, if Down then W.Node.ChildByField('end') else W.Node.ChildByField('start').ChildByField('rhs'), ALeast);
    end;
    lwPass  :
    begin
      Fn:= LowerCase(Trim(Txt(W.Node.ChildByField('entity'))));
      if Pos('.', Fn) > 0 then Exit(False);
      case ArgPass(Fn, W.Pos) of
        ifpValue: Result:= True;
        ifpRef  : Result:= CallAtLeast(W.Proc, W.Node, Fn, IntToStr(W.Pos), ALeast);
      else
        Result:= False;
      end;
    end;
  else
    Result:= False;
  end;
end;

function TLeastProver.VarAtLeast(const AProc: TTSNode; const AName: string; ALeast: Integer): Boolean;  // dl:ok too-many-exit-points -- REVIEWED 2026-12-24 IDXFACTS26: guard clauses, each one fail-closed reason
var
  D: TTSNode;
  S: TLeastScope;
  Key, Root: string;
  L: TList<TLeastWrite>;
  Assumed, P: Integer;
begin
  Result:= False;
  Dec(FBudget);
  if FBudget < 0 then Exit;
  Root:= AName.Split(['.'])[0];
  D:= AProc;
  while (not D.IsNull) and not ((D.NodeType = 'defProc') and ScopeOf(D).Names.Contains(Root)) do D:= D.Parent;
  if D.IsNull then Exit;
  S:= ScopeOf(D);
  if S.Opaque then Exit;
  Key:= Format('%d:%s', [D.StartByte, AName]);
  if FVisiting.TryGetValue(Key, Assumed) then Exit(ALeast <= Assumed);
  P:= S.Params.IndexOf(Root);
  FVisiting.Add(Key, ALeast);
  try
    if Root <> AName then
    begin
      { a member of a local record: the record itself is only ever cleared, or read }
      if P >= 0 then Exit;
      if S.Writes.TryGetValue(Root, L) then
        for var W: TLeastWrite in L do
          if W.Kind = lwAssign then
          begin
            if (ALeast > 0) or not StartsText('default', Trim(Txt(W.Node))) then Exit;
          end
          else if (W.Kind <> lwPass) or not WriteAtLeast(W, MaxInt) then Exit;
    end;
    if not S.Writes.TryGetValue(AName, L) then
    begin
      if P < 0 then Exit;
    end
    else
      for var W: TLeastWrite in L do
        if not WriteAtLeast(W, ALeast) then Exit;
    if (P >= 0) and (S.ByRef[P] <> 'o') and not ParamAtLeast(D, P, ALeast) then Exit;
    Result:= True;
  finally
    FVisiting.Remove(Key);
  end;
end;

function TLeastProver.BinaryValue(const AProc, N: TTSNode; ALeast: Integer): Boolean;
var
  L, R: TTSNode;
  Op, Word: string;
  K: Integer;

  function Literal(const E: TTSNode; out V: Integer): Boolean;
  begin
    V:= 0;
    var U: TTSNode:= Unwrapped(E);
    Result:= (not U.IsNull) and (((U.NodeType = 'literalNumber') and TryStrToInt(Trim(Txt(U)), V))
      or ((U.NodeType = 'identifier') and ConstOf(LowerCase(Txt(U)), V)));
  end;

begin
  L:= N.ChildByField('lhs');
  R:= N.ChildByField('rhs');
  Op:= OperatorOf(N);
  Word:= LowerCase(Trim(Txt(N.ChildByField('operator'))));
  if Op = 'kAdd' then
  begin
    if Literal(R, K) then Exit(ExprAtLeast(AProc, L, ALeast - K));
    if Literal(L, K) then Exit(ExprAtLeast(AProc, R, ALeast - K));
    Exit(ExprAtLeast(AProc, L, 0) and ExprAtLeast(AProc, R, ALeast));
  end;
  if Op = 'kSub' then Exit(Literal(R, K) and ExprAtLeast(AProc, L, ALeast + K));
  Result:= False;
  if ALeast > 0 then Exit;
  if Word = '*' then Exit(ExprAtLeast(AProc, L, 0) and ExprAtLeast(AProc, R, 0));
  if MatchStr(Word, ['div', 'mod', 'shr']) then Result:= Literal(R, K) and (K >= 0) and ExprAtLeast(AProc, L, 0);
end;

function TLeastProver.CallValue(const AProc, N: TTSNode; ALeast: Integer): Boolean;
var
  Fn: string;
  Args: TTSNode;
begin
  Fn:= LowerCase(Trim(Txt(N.ChildByField('entity'))));
  Args:= N.ChildByField('args');
  if MatchStr(Fn, ['length', 'abs', 'ord', 'sizeof', 'pos', 'default']) then Exit(ALeast <= 0);
  if Fn = 'high' then Exit(ALeast <= NEGATIVE);
  if (not Args.IsNull) and (Args.NamedChildCount = 1) and MatchStr(Fn, INT_CASTS) then Exit(ExprAtLeast(AProc, Args.NamedChild(0), ALeast));
  if (not Args.IsNull) and (Args.NamedChildCount = 2) and ((Fn = 'min') or (Fn = 'max')) then
    Exit((ExprAtLeast(AProc, Args.NamedChild(0), ALeast) and ((Fn = 'max') or ExprAtLeast(AProc, Args.NamedChild(1), ALeast)))
      or ((Fn = 'max') and ExprAtLeast(AProc, Args.NamedChild(1), ALeast)));
  Result:= (Pos('.', Fn) = 0) and CallAtLeast(AProc, N, Fn, IXF_RESULT, ALeast);
end;

function TLeastProver.ExprAtLeast(const AProc, E: TTSNode; ALeast: Integer): Boolean;  // dl:ok too-many-exit-points -- REVIEWED 2026-12-24 IDXFACTS26: one exit per expression shape
var
  N, P: TTSNode;
  V: Integer;
  Path: string;
  Counts: Boolean;   { X.Count, X.Length }
begin
  Dec(FBudget);
  N:= Unwrapped(E);
  if (FBudget < 0) or N.IsNull then Exit(False);
  if N.NodeType = 'literalNumber' then Exit(TryStrToInt(Trim(Txt(N)), V) and (V >= ALeast));
  if (N.NodeType = 'exprUnary') and (OperatorOf(N) = 'kSub') then
    Exit(TryStrToInt(Trim(Txt(N.ChildByField('operand'))), V) and (-V >= ALeast));
  if N.NodeType = 'exprBinary' then Exit(BinaryValue(AProc, N, ALeast));
  if N.NodeType = 'exprCall' then Exit(CallValue(AProc, N, ALeast));
  if N.NodeType = 'exprIf' then
    Exit(ExprAtLeast(AProc, N.ChildByField('then'), ALeast) and ExprAtLeast(AProc, N.ChildByField('else'), ALeast));
  if (N.NodeType <> 'identifier') and (N.NodeType <> 'exprDot') then Exit(False);
  Path:= PathOf(N);
  Counts:= (N.NodeType = 'exprDot') and MatchText(Trim(Txt(N.ChildByField('rhs'))), ['count', 'length']);
  if Path = '' then Exit(Counts and (ALeast <= 0));
  { a name some routine around declares is a variable; else a constant or a call without parentheses }
  P:= AProc;
  while not P.IsNull do
  begin
    if (P.NodeType = 'defProc') and ScopeOf(P).Names.Contains(Path.Split(['.'])[0]) then
    begin
      if not ScopeOf(P).Writes.ContainsKey(Path) then
      begin
        if Counts then Exit(ALeast <= 0);
        if (Pos('.', Path) = 0) and (ScopeOf(P).Params.IndexOf(Path) < 0) and ConstOf(Path, V) then Exit(V >= ALeast);
      end;
      Exit(VarAtLeast(AProc, Path, ALeast));
    end;
    P:= P.Parent;
  end;
  if N.NodeType <> 'identifier' then Exit(Counts and (ALeast <= 0));
  if ConstOf(Path, V) then Exit(V >= ALeast);
  Result:= CallAtLeast(AProc, N, Path, IXF_RESULT, ALeast);
end;

{ ---- the collector ---- }

type
  { Proves the slots of ONE routine: what a parameter or a call must give is written down as a term. }
  TFactProver = class(TLeastProver)
  strict private
    FRoot  : TTSNode;
    FModes : TIndexFactModes;
    FParams: TList<Integer>;
    FCalls : TList<string>;
  protected
    function ParamAtLeast(const AProc: TTSNode; AIndex, ALeast: Integer): Boolean; override;
    function CallAtLeast(const AProc, ACall: TTSNode; const ACallee, ASlot: string; ALeast: Integer): Boolean; override;
    function ArgPass(const ACallee: string; APos: Integer): TIndexFactPass; override;
  public
    constructor Create(const ARoot: TTSNode; const ASrc: TBytes; const AModes: TIndexFactModes);
    destructor Destroy; override;
    { 'least:S=L?terms' for a slot, '' when not proven }
    function LeastEntry(const AVar, ASlot: string): string;
    function RootScope: TLeastScope;
  end;

constructor TFactProver.Create(const ARoot: TTSNode; const ASrc: TBytes; const AModes: TIndexFactModes);
begin
  inherited Create(ASrc);
  FRoot  := ARoot;
  FModes := AModes;
  FParams:= TList<Integer>.Create;
  FCalls := TList<string>.Create;
end;

destructor TFactProver.Destroy;
begin
  FCalls.Free;
  FParams.Free;
  inherited Destroy;
end;

function TFactProver.RootScope: TLeastScope;
begin
  Result:= ScopeOf(FRoot);
end;

function TFactProver.ArgPass(const ACallee: string; APos: Integer): TIndexFactPass;
begin
  Result:= FModes(ACallee, APos);
end;

function TFactProver.ParamAtLeast(const AProc: TTSNode; AIndex, ALeast: Integer): Boolean;
begin
  Result:= (AProc.StartByte = FRoot.StartByte) and (ALeast <= 0);
  if Result and (FParams.IndexOf(AIndex) < 0) then FParams.Add(AIndex);
end;

function TFactProver.CallAtLeast(const AProc, ACall: TTSNode; const ACallee, ASlot: string; ALeast: Integer): Boolean;
var
  Args: TTSNode;
  Held: TArray<Integer>;
  Entry: string;
  KeepP, KeepC: Integer;
begin
  { only a routine of this unit: its name means the same to every reader }
  if (ALeast > 0) or (FCalls.Count >= MAX_CALLS) or (FModes(ACallee, 0) = ifpUnknown) then Exit(False);
  Held:= nil;
  Args:= if ACall.NodeType = 'exprCall' then ACall.ChildByField('args') else Default(TTSNode);
  if not Args.IsNull then
    for var I: Integer:= 0 to Args.NamedChildCount - 1 do
    begin
      if not MatchStr(Args.NamedChild(I).NodeType, ['identifier', 'literalNumber', 'exprBinary', 'exprCall', 'exprDot']) then Continue;
      KeepP:= FParams.Count;
      KeepC:= FCalls.Count;
      if ExprAtLeast(AProc, Args.NamedChild(I), 0) then Held:= Held + [I]
      else
      begin
        FParams.Count:= KeepP;
        FCalls.Count := KeepC;
      end;
    end;
  Entry:= Format('%s/%s/%d/%s', [ACallee, ASlot, ALeast, JoinInts(Held)]);
  if FCalls.IndexOf(Entry) < 0 then FCalls.Add(Entry);
  Result:= FCalls.Count <= MAX_CALLS;
end;

function TFactProver.LeastEntry(const AVar, ASlot: string): string;
begin
  Result:= '';
  if not RootScope.Writes.ContainsKey(AVar) then Exit;
  for var L: Integer in [0, NEGATIVE] do
  begin
    Restart;
    FParams.Clear;
    FCalls.Clear;
    if VarAtLeast(FRoot, AVar, L) then
    begin
      FParams.Sort;
      Result:= Format('least:%s=%d?%s', [ASlot, L, JoinInts(FParams.ToArray)]);
      for var C: string in FCalls do Result:= Result + '&' + C;  // dl:ok concat-in-loop -- REVIEWED 2026-12-24 IDXFACTS26: at most MAX_CALLS entries
      Exit;
    end;
  end;
end;

type
  { The size, noreturn, top and idx entries of one routine: one walk over its body's own statement list. }
  TSizeReader = class
  strict private
    FSrc  : TBytes;
    FBody : TTSNode;
    FScope: TLeastScope;
    FOut  : TList<string>;
    function Txt(const N: TTSNode): string;
    function Tight(const N: TTSNode): string;
    function Statements: TArray<TTSNode>;
    function ElementCount(const ARhs: TTSNode): Integer;
    function SizeText(const E: TTSNode): string;
    function CountEvents(const N: TTSNode; const AName: string): Integer;
    function OnlyRead(const N: TTSNode; const AName: string): Boolean;
    function HasWord(const N: TTSNode; const AWord: string; ABefore: Cardinal): Boolean;
    procedure ReadIndexed(const N: TTSNode; const AIsArray: TIndexFactIsArray);
    function Counted(const E: TTSNode; out AParam: Integer): Boolean;
  public
    constructor Create(const AProc: TTSNode; const ASrc: TBytes; AScope: TLeastScope; AOut: TList<string>);
    procedure ReadNoReturn;
    procedure ReadSizes;
    procedure ReadTop;
    procedure ReadParams(const AIsArray: TIndexFactIsArray);
  end;

constructor TSizeReader.Create(const AProc: TTSNode; const ASrc: TBytes; AScope: TLeastScope; AOut: TList<string>);
begin
  inherited Create;
  FSrc  := ASrc;
  FBody := AProc.ChildByField('body');
  FScope:= AScope;
  FOut  := AOut;
end;

function TSizeReader.Txt(const N: TTSNode): string;
begin
  Result:= SrcText(N, FSrc);
end;

function TSizeReader.Tight(const N: TTSNode): string;
begin
  Result:= '';
  for var C: Char in LowerCase(Txt(N)) do
    if C > ' ' then Result:= Result + C;  // dl:ok concat-in-loop -- REVIEWED 2026-12-24 IDXFACTS26: one short size expression
end;

{ The statements of the body's own list, wrappers with one child opened. }
function TSizeReader.Statements: TArray<TTSNode>;
var
  Block, S: TTSNode;
begin
  Result:= nil;
  Block:= FBody;
  { begin .. end: the list may sit one `statements` node down }
  for var I: Integer:= 0 to Block.NamedChildCount - 1 do
    if Block.NamedChild(I).NodeType = 'statements' then
    begin
      Block:= Block.NamedChild(I);
      Break;
    end;
  for var I: Integer:= 0 to Block.NamedChildCount - 1 do
  begin
    S:= Block.NamedChild(I);
    if IsTrivia(S) then Continue;
    while (S.NodeType = 'statement') and (S.NamedChildCount = 1) do S:= S.NamedChild(0);
    Result:= Result + [S];
  end;
end;

{ The identifier AWord occurs in N (outside nested routines and lambdas) and starts before ABefore. }
function TSizeReader.HasWord(const N: TTSNode; const AWord: string; ABefore: Cardinal): Boolean;
begin
  if N.IsNull or (N.StartByte >= ABefore) or MatchStr(N.NodeType, ['defProc', 'lambda']) then Exit(False);
  if (N.NodeType = 'identifier') and SameText(Txt(N), AWord) then Exit(True);
  for var I: Integer:= 0 to N.ChildCount - 1 do
    if HasWord(N.Child(I), AWord, ABefore) then Exit(True);
  Result:= False;
end;

procedure TSizeReader.ReadNoReturn;
begin
  if FScope.Opaque or HasWord(FBody, 'exit', High(Cardinal)) then Exit;
  for var S: TTSNode in Statements do
    if (S.NodeType = 'raise') or MatchStr(Tight(if S.NodeType = 'exprCall' then S.ChildByField('entity') else S), LEAVERS) then
    begin
      FOut.Add('nr');
      Exit;
    end;
end;

{ `[a, b, c]` / `TArray<T>.Create(a, b, c)`: the number of elements; 0 for anything else. }
function TSizeReader.ElementCount(const ARhs: TTSNode): Integer;
var
  R, Args: TTSNode;
begin
  Result:= 0;
  R:= Unwrapped(ARhs);
  if R.IsNull then Exit;
  if R.NodeType = 'exprBrackets' then Args:= R
  else if (R.NodeType = 'exprCall') and StartsText('tarray<', Tight(R.ChildByField('entity'))) and EndsText('>.create', Tight(R.ChildByField('entity'))) then
    Args:= R.ChildByField('args')
  else Exit;
  if Args.IsNull then Exit;
  for var I: Integer:= 0 to Args.NamedChildCount - 1 do
    if not IsTrivia(Args.NamedChild(I)) then
    begin
      if Args.NamedChild(I).NodeType = 'range' then Exit(0);
      Inc(Result);
    end;
end;

{ Every place that may change the size of AName, nested routines included. }
function TSizeReader.CountEvents(const N: TTSNode; const AName: string): Integer;
var
  Fn: string;
  Args: TTSNode;
begin
  Result:= 0;
  if N.IsNull then Exit;
  if N.NodeType = 'assignment' then
  begin
    if Tight(N.ChildByField('lhs')) = AName then Inc(Result);
  end
  else if (N.NodeType = 'exprUnary') and (OperatorOf(N) = 'kAt') then
  begin
    if Tight(N.ChildByField('operand')) = AName then Inc(Result);
  end
  else if N.NodeType = 'exprCall' then
  begin
    Fn:= Tight(N.ChildByField('entity'));
    Args:= N.ChildByField('args');
    if (not Args.IsNull) and not MatchStr(Fn, ['length', 'high', 'low']) then
      for var I: Integer:= 0 to Args.NamedChildCount - 1 do
        if (Tight(Args.NamedChild(I)) = AName) or ((Fn = 'exit') and (AName = WORD_RESULT)) then Inc(Result);
  end;
  for var I: Integer:= 0 to N.ChildCount - 1 do Inc(Result, CountEvents(N.Child(I), AName));
end;

{ N names the parameter AName only as `P.Count`, `P[..]`, Length / High / Low of it, or in `for x in P`. }
function TSizeReader.OnlyRead(const N: TTSNode; const AName: string): Boolean;
var
  P, G: TTSNode;
begin
  if N.IsNull then Exit(True);
  if (N.NodeType = 'identifier') and SameText(Txt(N), AName) then
  begin
    P:= N.Parent;
    if P.NodeType = 'exprDot' then Exit((not (P.ChildByField('lhs') = N)) or SameText(Txt(P.ChildByField('rhs')), 'count'));
    if P.NodeType = 'exprArgs' then
    begin
      G:= P.Parent;
      if G.NodeType = 'exprSubscript' then Exit(True);
      Exit(MatchStr(Tight(G.ChildByField('entity')), ['length', 'high', 'low']));
    end;
    Exit(MatchStr(P.NodeType, ['exprSubscript', 'foreach']));
  end;
  for var I: Integer:= 0 to N.ChildCount - 1 do
    if not OnlyRead(N.Child(I), AName) then Exit(False);
  Result:= True;
end;

{ 'cnt.K' / 'len.K' / 'n.V' for a size expression, '' when it is none of these. }
function TSizeReader.SizeText(const E: TTSNode): string;
var
  T, Kind, Nm: string;
  V: Integer;
begin
  Result:= '';
  T:= Tight(E);
  if TryStrToInt(T, V) then Exit('n.' + IntToStr(V));
  if EndsStr('.count', T) then
  begin
    Kind:= 'cnt.';
    Nm:= Copy(T, 1, Length(T) - Length('.count'));
  end
  else if StartsStr('length(', T) and EndsStr(')', T) then
  begin
    Kind:= 'len.';
    Nm:= Copy(T, Length('length(') + 1, Length(T) - Length('length()'));
  end
  else Exit;
  V:= FScope.Params.IndexOf(Nm);
  if (V >= 0) and (FScope.ByRef[V] = ' ') and OnlyRead(FBody, Nm) then Result:= Kind + IntToStr(V);
end;

procedure TSizeReader.ReadSizes;
var
  Slots, Exprs: TList<string>;   { the slots of the current run of SetLength statements, and their size expressions }
  Args: TTSNode;
  Name, Slot, Sz: string;
  N: Integer;

  { the slot the lower-case name has, '' for none that a caller sees }
  function SlotOf(const AName: string): string;
  begin
    if (AName = WORD_RESULT) and FScope.IsFunc then Exit(IXF_RESULT);
    var P: Integer:= FScope.Params.IndexOf(AName);
    Result:= if (P >= 0) and (FScope.ByRef[P] <> ' ') then IntToStr(P) else '';
  end;

  { a size that reads the same twice in a row: names, members, numbers, Length }
  function Plain(const E: string): Boolean;
  begin
    Result:= E <> '';
    for var C: Char in StringReplace(E, 'length(', '', [rfReplaceAll]).Replace(')', '') do
      if not CharInSet(C, ['a'..'z', '0'..'9', '_', '.', '+', '-', '*']) then Exit(False);
  end;

begin
  if FScope.Opaque then Exit;
  Slots:= TList<string>.Create;
  Exprs:= TList<string>.Create;
  try
    for var S: TTSNode in Statements do
    begin
      if HasWord(FBody, 'exit', S.StartByte) then Exit;
      Slot:= '';
      if (S.NodeType = 'exprCall') and (Tight(S.ChildByField('entity')) = 'setlength') then
      begin
        Args:= S.ChildByField('args');
        if (not Args.IsNull) and (Args.NamedChildCount = 2) then
        begin
          Name:= Tight(Args.NamedChild(0));
          Slot:= SlotOf(Name);
        end;
        if (Slot = '') or (CountEvents(FBody, Name) <> 1) then Continue;
        Sz:= SizeText(Args.NamedChild(1));
        if Sz <> '' then FOut.Add('size:' + Slot + '=' + Sz);
        if Plain(Tight(Args.NamedChild(1))) then
        begin
          for var I: Integer:= 0 to Slots.Count - 1 do
            if Exprs[I] = Tight(Args.NamedChild(1)) then FOut.Add('pair:' + Slots[I] + '|' + Slot);
          Slots.Add(Slot);
          Exprs.Add(Tight(Args.NamedChild(1)));
        end;
        Continue;
      end;
      Slots.Clear;
      Exprs.Clear;
      if S.NodeType <> 'assignment' then Continue;
      Name:= Tight(S.ChildByField('lhs'));
      Slot:= SlotOf(Name);
      if Slot = '' then Continue;
      N:= ElementCount(S.ChildByField('rhs'));
      if (N > 0) and (CountEvents(FBody, Name) = 1) then FOut.Add('size:' + Slot + '=n.' + IntToStr(N));
    end;
  finally
    Exprs.Free;
    Slots.Free;
  end;
end;

{ E is the counter of a loop `for i := .. to High(P)` (or Length(P) - 1) around it, written nowhere else, P an array
  parameter taken by value. }
function TSizeReader.Counted(const E: TTSNode; out AParam: Integer): Boolean;
var
  P: TTSNode;
  I, T: string;
  L: TList<TLeastWrite>;
begin
  Result:= False;
  AParam:= NEGATIVE;
  if E.NodeType <> 'identifier' then Exit;
  I:= LowerCase(Txt(E));
  if (not FScope.Writes.TryGetValue(I, L)) or (L.Count <> 1) or (L[0].Kind <> lwFor) then Exit;
  P:= E.Parent;
  while (not P.IsNull) and not (P = L[0].Node) do P:= P.Parent;
  if P.IsNull then Exit;
  for var K: Integer:= 0 to P.ChildCount - 1 do
    if P.Child(K).NodeType = 'kDownto' then Exit;
  T:= Tight(P.ChildByField('end'));
  for var K: Integer:= 0 to FScope.Params.Count - 1 do
    if ((T = 'high(' + FScope.Params[K] + ')') or (T = 'length(' + FScope.Params[K] + ')-1')) and (FScope.ByRef[K] = ' ')
      and not FScope.Writes.ContainsKey(FScope.Params[K]) then AParam:= K;
  Result:= AParam >= 0;
end;

procedure TSizeReader.ReadTop;
var
  L: TList<TLeastWrite>;
  Param, K, V: Integer;
begin
  Param:= NEGATIVE;
  if FScope.Opaque or (not MatchStr(FScope.ResultType, INT_TYPES)) or not FScope.Writes.TryGetValue(WORD_RESULT, L) then Exit;
  for var W: TLeastWrite in L do
  begin
    if W.Kind <> lwAssign then Exit;
    if TryStrToInt(Tight(W.Node), V) and (V < 0) then Continue;
    if (not Counted(W.Node, K)) or ((Param >= 0) and (Param <> K)) then Exit;
    Param:= K;
  end;
  if Param >= 0 then FOut.Add('top:' + IXF_RESULT + '=' + IntToStr(Param));
end;

procedure TSizeReader.ReadIndexed(const N: TTSNode; const AIsArray: TIndexFactIsArray);
var
  Arr, Idx, Slot: string;
  Args: TTSNode;
  K, T: Integer;
begin
  if N.IsNull or MatchStr(N.NodeType, ['defProc', 'lambda']) then Exit;
  if N.NodeType = 'exprSubscript' then
  begin
    Args:= N.ChildByField('args');
    Arr := Tight(N.ChildByField('entity'));
    if (not Args.IsNull) and (Args.NamedChildCount = 1) then
    begin
      Idx:= Tight(Args.NamedChild(0));
      K:= FScope.Params.IndexOf(Idx);
      if (K >= 0) and (not FScope.Writes.ContainsKey(Idx)) and not FScope.Compared.Contains(Idx) then
      begin
        T:= FScope.Params.IndexOf(Arr);
        Slot:= '';
        if T >= 0 then
        begin
          if TIndexFacts.IsArrayType(FScope.Types[T]) then Slot:= IntToStr(T);
        end
        else if (not FScope.Names.Contains(Arr)) and AIsArray(Arr) then Slot:= '.' + Arr;
        if (Slot <> '') and (FOut.IndexOf(Format('idx:%d=%s', [K, Slot])) < 0) then FOut.Add(Format('idx:%d=%s', [K, Slot]));
      end;
    end;
  end;
  for var I: Integer:= 0 to N.ChildCount - 1 do ReadIndexed(N.Child(I), AIsArray);
end;

procedure TSizeReader.ReadParams(const AIsArray: TIndexFactIsArray);
begin
  if (not FScope.Opaque) and (FScope.Params.Count > 0) then ReadIndexed(FBody, AIsArray);
end;

{ ---- TIndexFacts ---- }

class function TIndexFacts.IsArrayType(const ATypeText: string): Boolean;
var
  T: string;
begin
  T:= LowerCase(Trim(ATypeText));
  Result:= StartsStr('array', T) or StartsStr('tarray', T) or (T = 'tbytes');
end;

class function TIndexFacts.Collect(const AProc: TTSNode; const ASrc: TBytes; const AModes: TIndexFactModes;
  const AIsArray: TIndexFactIsArray): string;
var
  Prover: TFactProver;
  Reader: TSizeReader;
  Facts: TList<string>;
  Scope: TLeastScope;

  procedure AddLeast(const AVar, ASlot: string);
  begin
    var E: string:= Prover.LeastEntry(AVar, ASlot);
    if E <> '' then Facts.Add(E);
  end;

begin
  Result:= '';
  if AProc.IsNull or AProc.ChildByField('body').IsNull then Exit;
  Reader:= nil;
  Facts := TList<string>.Create;
  Prover:= TFactProver.Create(AProc, ASrc, AModes);
  try
    Scope:= Prover.RootScope;
    Reader:= TSizeReader.Create(AProc, ASrc, Scope, Facts);
    Reader.ReadNoReturn;
    Reader.ReadSizes;
    if not Scope.Opaque then
    begin
      if MatchStr(Scope.ResultType, INT_TYPES) then AddLeast(WORD_RESULT, IXF_RESULT);
      for var I: Integer:= 0 to Scope.Params.Count - 1 do
        if (Scope.ByRef[I] <> ' ') and MatchStr(Scope.Types[I], INT_TYPES) then AddLeast(Scope.Params[I], IntToStr(I));
    end;
    Reader.ReadTop;
    Reader.ReadParams(AIsArray);
    Result:= string.Join(';', Facts.ToArray);
  finally
    Reader.Free;
    Prover.Free;
    Facts.Free;
  end;
end;

end.