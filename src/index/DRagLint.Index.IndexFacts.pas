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
    class function Size(const AFacts, ASlot: string; out AKind: string; out AValue: Integer): Boolean; static;  // dl:ok primitive-obsession@dfb0 -- REVIEWED 2026-12-24 SELFLZ26: a parser of one stored text entry: text in, its parts out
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

  /// <summary>How a variable is written: a value, Inc, a for loop, a by-reference argument, anything else.</summary>
  TLeastWriteKind = (lwAssign, lwInc, lwFor, lwPass, lwBad);

  /// <summary>One write of a variable, as TLeastProver reads it.</summary>
  TLeastWrite = record
    Kind : TLeastWriteKind;
    Node : TTSNode;   { the value written / the step / the for statement / the call }
    Proc : TTSNode;   { the routine the write stands in }
    Pos  : Integer;   { lwPass: the argument number }
  end;

  /// <summary>The names one routine declares and every write of them in it and in the routines nested in it.</summary>
  /// <remarks>Built and owned by TLeastProver.</remarks>
  TLeastScope = class
  strict private
    FParams    : TList<string>;
    FTypes     : TList<string>;
    FByRef     : TList<Char>;
    FNames     : THashSet<string>;
    FCompared  : THashSet<string>;
    FWrites    : TObjectDictionary<string, TList<TLeastWrite>>;
    FOpaque    : Boolean;
    FIsFunc    : Boolean;
    FResultType: string;
  public
    /// <summary>Constructor. The scope starts empty.</summary>
    constructor Create;
    /// <summary>Frees the lists.</summary>
    destructor Destroy; override;
    /// <summary>The parameter names, in order, lower-cased.</summary>
    property Params: TList<string> read FParams;
    /// <summary>Their type texts, lower-cased.</summary>
    property Types: TList<string> read FTypes;
    /// <summary>How each is passed: ' ' by value or const, 'v' var, 'o' out.</summary>
    property ByRef: TList<Char> read FByRef;
    /// <summary>Every name the routine declares, Result included.</summary>
    property Names: THashSet<string> read FNames;
    /// <summary>The names a comparison in it tests.</summary>
    property Compared: THashSet<string> read FCompared;
    /// <summary>The writes per name or record.member path.</summary>
    property Writes: TObjectDictionary<string, TList<TLeastWrite>> read FWrites;
    /// <summary>A with, goto or asm hides what is written.</summary>
    property Opaque: Boolean read FOpaque write FOpaque;
    /// <summary>It is a function.</summary>
    property IsFunc: Boolean read FIsFunc write FIsFunc;
    /// <summary>The function's type text, lower-cased.</summary>
    property ResultType: string read FResultType write FResultType;
  end;

  /// <summary>Proves that an integer expression of one parsed file is at least a constant, from every write of the
  /// variables it names, whatever the order they run in.</summary>
  /// <remarks>
  /// A greatest fixpoint: a variable met again while it is being proven counts as proven for that bound, which holds
  /// because each accepted write keeps the bound when its inputs do. Order does not matter, so no guard is read; the
  /// price is that a variable that is ever stepped down proves nothing. Descendants say what a parameter and a call
  /// give. Not thread-safe; one instance per file.
  /// </remarks>
  TLeastProver = class abstract  // dl:ok high-response@a153, instability@a153 -- REVIEWED 2026-12-24 IDXFACTS26: one syntactic prover; the count is TTSNode reads; REVIEWED 2026-12-24 SELFLZ26: a leaf over the syntax tree: it depends on the tree types and nothing else uses its insides
  strict private
    FSrc     : TBytes;
    FScopes  : TObjectDictionary<Cardinal, TLeastScope>;
    type
      TFirstUse = (fuNone, fuWrite, fuRead);
      TGather   = record     { the walk ScopeOf runs: the scope it fills, its routine, the innermost routine around the node }
        Scope: TLeastScope;
        Root : TTSNode;
        Owner: TTSNode;
      end;
    var
    FVisiting: TDictionary<string, Integer>;
    FBudget  : Integer;
    FDies    : TDictionary<Cardinal, Boolean>;  { per for loop: DiesInLoop }
    FGather  : TGather;
    FJumps   : TDictionary<string, TTSNode>;    { the jumps FirstUse met while the value it follows was alive; see NoteJump }
    procedure FileWrite(const AName: string; AKind: TLeastWriteKind; const ANode: TTSNode; APos: Integer = 0);
    procedure NoteJump(const N: TTSNode);
    function FirstUse(const N: TTSNode; const AName: string): TFirstUse;
    function ReadAfter(const AFrom: TTSNode; const AName: string): Boolean;
    function ReadAfterJump(const AJump: TTSNode; const AName: string): Boolean;
    function DiesInLoop(const AFor: TTSNode; const AName: string): Boolean;
    function TargetOf(const N: TTSNode): string;
    function IsOwnName(const AProc: TTSNode; const APath: string): Boolean;  // dl:ok query-name-with-effect@47fe -- REVIEWED 2026-12-24 SELFLZ26: the effect is the filled scope cache
    procedure NoteCompared(const N: TTSNode);
    procedure GatherCall(const N: TTSNode);
    procedure GatherNode(const N: TTSNode);
    procedure Gather(const N: TTSNode);
    procedure Declare(const N: TTSNode; AScope: TLeastScope);
    procedure DeclareInline(const N: TTSNode; AScope: TLeastScope);
    function Shadowed(const AOwner, ARoot: TTSNode; const AName: string): Boolean;
    function CallValue(const AProc, N: TTSNode; ALeast: Integer): Boolean;
    function BinaryValue(const AProc, N: TTSNode; ALeast: Integer): Boolean;
    function WriteAtLeast(const W: TLeastWrite; ALeast: Integer): Boolean;
  protected
    /// <summary>The source text of a node.</summary>
    /// <param name="N">The node; null gives ''.</param>
    /// <returns>Its text, as written.</returns>
    function Txt(const N: TTSNode): string;
    /// <summary>The variable an expression names.</summary>
    /// <param name="N">The expression, parentheses allowed.</param>
    /// <returns>A lower-case `name` or `name.member`, '' for anything else.</returns>
    function PathOf(const N: TTSNode): string;
    /// <summary>Adds what a routine's header alone declares: the parameters and the result.</summary>
    /// <param name="AProc">The routine's defProc node.</param>
    /// <param name="AScope">The scope that takes them.</param>
    procedure ReadHead(const AProc: TTSNode; AScope: TLeastScope);  // dl:ok feature-envy@2f1c -- REVIEWED 2026-12-24 SELFLZ26: fills or reads the scope record it is handed; the scope is plain data on purpose
    /// <summary>The declarations and writes of a routine; cached.</summary>
    /// <param name="AProc">Its defProc node.</param>
    /// <returns>The scope, owned by this prover.</returns>
    function ScopeOf(const AProc: TTSNode): TLeastScope;
    /// <summary>Every value a parameter can start with is at least a bound.</summary>
    /// <param name="AProc">The routine.</param>
    /// <param name="AIndex">The parameter's 0-based number.</param>
    /// <param name="ALeast">The bound.</param>
    /// <returns>True when that is known.</returns>
    function ParamAtLeast(const AProc: TTSNode; AIndex, ALeast: Integer): Boolean; virtual; abstract;
    /// <summary>A call leaves at least a bound in a slot (Result, or an argument it takes by reference).</summary>
    /// <param name="AProc">The routine that calls.</param>
    /// <param name="ACall">The call, or the bare name of a call with no arguments.</param>
    /// <param name="ACallee">The callee's lower-case name.</param>
    /// <param name="ASlot">`r` or the 0-based argument number.</param>
    /// <param name="ALeast">The bound.</param>
    /// <returns>True when that is known.</returns>
    function CallAtLeast(const AProc, ACall: TTSNode; const ACallee, ASlot: string; ALeast: Integer): Boolean; virtual; abstract;
    /// <summary>How a callee takes an argument.</summary>
    /// <param name="ACallee">Its lower-case name.</param>
    /// <param name="APos">The 0-based argument number.</param>
    /// <returns>By value, by reference, or unknown.</returns>
    function ArgPass(const ACallee: string; APos: Integer): TIndexFactPass; virtual; abstract;
    /// <summary>The value of a named constant.</summary>
    /// <param name="AName">The lower-case name.</param>
    /// <param name="AValue">Its value; 0 when False.</param>
    /// <returns>False when it is no known integer constant.</returns>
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
  TIndexFacts = class  // dl:ok instability@1ae5 -- REVIEWED 2026-12-24 SELFLZ26: a leaf over the syntax tree: it depends on the tree types and nothing else uses its insides
  public
    /// <summary>The index-facts text of a routine.</summary>
    /// <param name="AProc">Its defProc node.</param>
    /// <param name="ASrc">The bytes the tree was parsed from.</param>
    /// <param name="AModes">How the routines of the unit take their arguments.</param>
    /// <param name="AIsArray">Which outer names are arrays (idx entries of fields).</param>
    /// <returns>The entries joined by ';', '' when nothing is proven.</returns>
    /// <remarks>Purely syntactic and per routine: no store, no other file.</remarks>
    class function Collect(const AProc: TTSNode; const ASrc: TBytes; const AModes: TIndexFactModes;  // dl:ok feature-envy@4c2f -- REVIEWED 2026-12-24 SELFLZ26: fills or reads the scope record it is handed; the scope is plain data on purpose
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
  LOOP_NODES: array[0..3] of string = ('while', 'repeat', 'for', 'foreach');
  ROUTINE_NODES: array[0..1] of string = ('defProc', 'lambda');
  JUMP_CONTINUE = 'continue';
  JUMP_EXIT     = 'exit';
  JUMP_BLOCKS: array[0..4] of string = ('while', 'repeat', 'for', 'foreach', 'try');
  JUMP_WORDS: array[0..2] of string = (JUMP_CONTINUE, 'break', JUMP_EXIT);
  BRANCH_NODES: array[0..7] of string = ('if', 'ifElse', 'case', 'caseCase', 'while', 'for', 'foreach', 'try');
  PAIR_ARGS    = 2;     { Min(a, b), SetLength(a, n) }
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
  for var V: Integer in AValues do Result:= Result + (if Result = '' then '' else ',') + IntToStr(V);  // dl:ok concat-in-loop@af7f -- REVIEWED 2026-12-24 IDXFACTS26: a handful of parameter numbers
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
    if StartsStr('pair:', E) then Result:= Result + (if Result = '' then '' else ';') + Copy(E, Length('pair:') + 1, MaxInt);  // dl:ok concat-in-loop@0e52 -- REVIEWED 2026-12-24 IDXFACTS26: a handful of slots
end;

class function TIndexFactText.Least(const AFacts, ASlot: string; ALeast: Integer; out AParams: TArray<Integer>;
  out ACalls: TArray<TIndexFactCall>): Boolean;
const
  CALL_PARTS = 4;
var
  V    : string;
  Terms: string;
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
  FParams  := TList<string>.Create;
  FTypes   := TList<string>.Create;
  FByRef   := TList<Char>.Create;
  FNames   := THashSet<string>.Create;
  FCompared:= THashSet<string>.Create;
  FWrites  := TObjectDictionary<string, TList<TLeastWrite>>.Create([doOwnsValues]);
end;

destructor TLeastScope.Destroy;
begin
  FWrites.Free;
  FCompared.Free;
  FNames.Free;
  FByRef.Free;
  FTypes.Free;
  FParams.Free;
  inherited Destroy;
end;

{ ---- TLeastProver ---- }

constructor TLeastProver.Create(const ASrc: TBytes);
begin
  inherited Create;
  FSrc     := ASrc;
  FScopes  := TObjectDictionary<Cardinal, TLeastScope>.Create([doOwnsValues]);
  FVisiting:= TDictionary<string, Integer>.Create;
  FDies:= TDictionary<Cardinal, Boolean>.Create;
  FJumps:= TDictionary<string, TTSNode>.Create;
  FBudget  := PROOF_BUDGET;
end;

destructor TLeastProver.Destroy;
begin
  FJumps.Free;
  FDies.Free;
  FVisiting.Free;
  FScopes.Free;
  inherited Destroy;
end;

procedure TLeastProver.Restart;  // dl:ok method-order@4c3a -- REVIEWED 2026-12-24 SELFLZ26: bodies stand helper first, each after what it calls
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
  U: TTSNode;
  L: TTSNode;
  R: TTSNode;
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
  T : TTSNode;
  Dv: TTSNode;
  C : TTSNode;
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

{ What AProc's header alone declares: the parameters and the result. }
procedure TLeastProver.ReadHead(const AProc: TTSNode; AScope: TLeastScope);
var
  Head : TTSNode;
  TypeN: TTSNode;
begin
  Head:= AProc.ChildByField('header');
  Declare(Head, AScope);
  TypeN:= Head.ChildByField('type');
  AScope.IsFunc:= not TypeN.IsNull;
  AScope.ResultType:= LowerCase(Trim(Txt(TypeN)));
  if AScope.IsFunc then AScope.Names.Add(WORD_RESULT);
end;

function TLeastProver.ScopeOf(const AProc: TTSNode): TLeastScope;  // dl:ok separate-query-from-modifier@d60b -- REVIEWED 2026-12-24 SELFLZ26: the mutation is the scope cache
var
  Head: TTSNode;
begin
  if FScopes.TryGetValue(AProc.StartByte, Result) then Exit;
  Result:= TLeastScope.Create;
  FScopes.Add(AProc.StartByte, Result);
  Head:= AProc.ChildByField('header');
  ReadHead(AProc, Result);
  for var I: Integer:= 0 to AProc.ChildCount - 1 do
    if MatchStr(AProc.Child(I).NodeType, ['declVars', 'declConsts']) then Declare(AProc.Child(I), Result);
  DeclareInline(AProc.ChildByField('body'), Result);
  { FileWrite asks ScopeOf for the nested routines on the way, which runs this walk for them: keep ours }
  var Outer: TGather:= FGather;
  FGather.Scope:= Result;
  FGather.Root := AProc;
  FGather.Owner:= AProc;
  for var I: Integer:= 0 to AProc.ChildCount - 1 do
    if AProc.Child(I).StartByte <> Head.StartByte then Gather(AProc.Child(I));
  FGather:= Outer;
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

{ Files the write ANode of AName, in the routine AOwner (null: inside a lambda, not read), when AName is the root's own. }
procedure TLeastProver.FileWrite(const AName: string; AKind: TLeastWriteKind; const ANode: TTSNode; APos: Integer);
var
  L: TList<TLeastWrite>;
  W: TLeastWrite;
  Root: string;
begin
  if AName = '' then Exit;
  Root:= AName.Split(['.'])[0];
  if (not FGather.Owner.IsNull) and Shadowed(FGather.Owner, FGather.Root, Root) then Exit;
  if not FGather.Scope.Names.Contains(Root) then Exit;
  if not FGather.Scope.Writes.TryGetValue(AName, L) then
  begin
    L:= TList<TLeastWrite>.Create;
    FGather.Scope.Writes.Add(AName, L);
  end;
  W.Kind:= if FGather.Owner.IsNull then lwBad else AKind;
  W.Node:= ANode;
  W.Proc:= FGather.Owner;
  W.Pos := APos;
  L.Add(W);
end;

{ The variable a target writes: a path, or the name an inline `var X` declares. }
function TLeastProver.TargetOf(const N: TTSNode): string;
begin
  if N.IsNull or not MatchStr(N.NodeType, ['varAssignDef', 'varDef']) then Exit(PathOf(N));
  for var I: Integer:= 0 to N.ChildCount - 1 do
    if N.Child(I).NodeType = 'identifier' then Exit(LowerCase(Txt(N.Child(I))));
  Result:= '';
end;

{ The routine's own name on the left of an assignment is its Result. }
function TLeastProver.IsOwnName(const AProc: TTSNode; const APath: string): Boolean;
var
  Nm: string;
begin
  if AProc.IsNull or (APath = '') or not ScopeOf(AProc).IsFunc then Exit(False);
  Nm:= Txt(AProc.ChildByField('header').ChildByField('name'));
  Result:= SameText(APath, Copy(Nm, LastDelimiter('.', Nm) + 1, MaxInt));
end;

{ The names a comparison tests: identifiers outside a subscript. }
procedure TLeastProver.NoteCompared(const N: TTSNode);
begin
  if N.IsNull or (N.NodeType = 'exprSubscript') then Exit;
  if N.NodeType = 'identifier' then FGather.Scope.Compared.Add(LowerCase(Txt(N)));
  for var I: Integer:= 0 to N.ChildCount - 1 do NoteCompared(N.Child(I));
end;

{ The writes a call may make: Inc / Dec / Exit(v), a method call on the variable, a by-reference argument. }
procedure TLeastProver.GatherCall(const N: TTSNode);
var
  Ent : TTSNode;
  Args: TTSNode;
  Fn: string;
begin
  Ent := N.ChildByField('entity');
  Args:= N.ChildByField('args');
  Fn:= LowerCase(Trim(Txt(Ent)));
  if (not Ent.IsNull) and (Ent.NodeType = 'exprDot') then
  begin
    FileWrite(PathOf(Ent.ChildByField('lhs')), lwBad, N);
    Fn:= Copy(Fn, LastDelimiter('.', Fn) + 1, MaxInt);
  end;
  if MatchStr(Fn, ['inrange', 'ensurerange', 'assert']) then NoteCompared(Args);
  if Args.IsNull or (Args.NamedChildCount = 0) then Exit;
  if Fn = 'inc' then  // dl:ok used-as-enum@0937 -- REVIEWED 2026-12-24 SELFLZ26: names as they stand in the source or in the grammar, compared where they are read
    FileWrite(PathOf(Args.NamedChild(0)), lwInc, if Args.NamedChildCount > 1 then Args.NamedChild(1) else Default(TTSNode))
  else if Fn = 'dec' then FileWrite(PathOf(Args.NamedChild(0)), lwBad, N)
  else if Fn = 'exit' then
  begin
    if (not FGather.Owner.IsNull) and ScopeOf(FGather.Owner).IsFunc then FileWrite(WORD_RESULT, lwAssign, Args.NamedChild(0));
  end
  else if not MatchStr(Fn, READERS) then
    for var I: Integer:= 0 to Args.NamedChildCount - 1 do FileWrite(PathOf(Args.NamedChild(I)), lwPass, N, I);
end;

{ What the node N itself writes; its children are Gather's. }
procedure TLeastProver.GatherNode(const N: TTSNode);
var
  T   : string;
  Path: string;
begin
  T:= N.NodeType;
  if MatchStr(T, ['with', 'goto', 'label']) or StartsText('asm', T) then FGather.Scope.Opaque:= True
  else if T = 'assignment' then
  begin
    Path:= TargetOf(N.ChildByField('lhs'));
    if IsOwnName(FGather.Owner, Path) then Path:= WORD_RESULT;
    FileWrite(Path, lwAssign, N.ChildByField('rhs'));
  end
  else if T = 'for' then FileWrite(TargetOf(N.ChildByField('start').ChildByField('lhs')), lwFor, N)
  else if T = 'foreach' then FileWrite(TargetOf(N.ChildByField('iterator')), lwBad, N)
  else if (T = 'exprUnary') and (OperatorOf(N) = 'kAt') then
  begin
    Path:= PathOf(N.ChildByField('operand'));
    FileWrite(Path, lwBad, N);
    if ContainsStr(Path, '.') then FileWrite(Path.Split(['.'])[0], lwBad, N);
  end
  else if (T = 'exprBinary') and MatchStr(OperatorOf(N), COMPARE_OPS) then NoteCompared(N)
  else if T = 'exprCall' then GatherCall(N);
end;

{ Files every write of the names FGather.Scope declares in the subtree N. }
procedure TLeastProver.Gather(const N: TTSNode);
var
  Outer: TTSNode;
  Start: TTSNode;
begin
  if N.IsNull then Exit;
  Outer:= FGather.Owner;
  if N.NodeType = 'lambda' then FGather.Owner:= Default(TTSNode)
  else if (N.NodeType = 'defProc') and not Outer.IsNull then FGather.Owner:= N;
  GatherNode(N);
  { the start assignment of a for loop is the loop's own write }
  Start:= if N.NodeType = 'for' then N.ChildByField('start') else Default(TTSNode);
  for var I: Integer:= 0 to N.ChildCount - 1 do
    if (not Start.IsNull) and (N.Child(I) = Start) then Gather(Start.ChildByField('rhs'))
    else Gather(N.Child(I));
  FGather.Owner:= Outer;
end;

{ The nearest node around N whose type is one of ATypes, in N's own routine; null when there is none. }
function EnclosingOf(const N: TTSNode; const ATypes: array of string): TTSNode;
begin
  Result:= N.Parent;
  while (not Result.IsNull) and not MatchStr(Result.NodeType, ATypes) do
  begin
    if MatchStr(Result.NodeType, ROUTINE_NODES) then Exit(Default(TTSNode));
    Result:= Result.Parent;
  end;
end;

{ Keeps the identifier N in FJumps when it is a Continue, Break or Exit. Two jumps with the same word from the same
  block of a loop or try go the same way: one is enough. }
procedure TLeastProver.NoteJump(const N: TTSNode);
var
  Word : string;
  Block: TTSNode;
begin
  Word:= LowerCase(Txt(N));
  if not MatchStr(Word, JUMP_WORDS) then Exit;
  Block:= EnclosingOf(N, JUMP_BLOCKS);
  if not Block.IsNull then FJumps.TryAdd(Format('%s:%d', [Word, Block.StartByte]), N);
end;

{ What running N does first with the variable AName, on the way that reads it when there is one. A write in a branch or
  a loop body kills the value on that way only. A jump passed before that use goes to FJumps. }
function TLeastProver.FirstUse(const N: TTSNode; const AName: string): TFirstUse;
var
  Own: Boolean;
begin
  if N.IsNull then Exit(fuNone);
  if N.NodeType = 'identifier' then
  begin
    NoteJump(N);
    Exit(if LowerCase(Txt(N)) = AName then fuRead else fuNone);
  end;
  Own:= ((N.NodeType = 'assignment') and (TargetOf(N.ChildByField('lhs')) = AName))
    or ((N.NodeType = 'for') and (TargetOf(N.ChildByField('start').ChildByField('lhs')) = AName));
  if Own then
  begin
    var From: TTSNode:= if N.NodeType = 'for' then N.ChildByField('start').ChildByField('rhs') else N.ChildByField('rhs');
    Exit(if (FirstUse(From, AName) = fuRead) or (FirstUse(N.ChildByField('end'), AName) = fuRead) then fuRead else fuWrite);
  end;
  Result:= fuNone;
  for var I: Integer:= 0 to N.ChildCount - 1 do
  begin
    Result:= FirstUse(N.Child(I), AName);
    if (Result = fuWrite) and MatchStr(N.NodeType, BRANCH_NODES) then Result:= fuNone;
    if Result <> fuNone then Exit;
  end;
end;

{ The value AName has when the statement AFrom ends is read before it is written, jumps not followed. }
function TLeastProver.ReadAfter(const AFrom: TTSNode; const AName: string): Boolean;
var
  C: TTSNode;
  P: TTSNode;
  Use: TFirstUse;
begin
  C:= AFrom;
  P:= C.Parent;
  Use:= fuNone;
  while (Use = fuNone) and (not P.IsNull) and (P.NodeType <> 'defProc') do
  begin
    { the other branch does not run after this one }
    if not MatchStr(P.NodeType, ['if', 'ifElse', 'case', 'caseCase']) then
    begin
      var Later: Boolean:= False;
      for var I: Integer:= 0 to P.ChildCount - 1 do
      begin
        if Later and (Use = fuNone) then Use:= FirstUse(P.Child(I), AName);
        if P.Child(I) = C then Later:= True;
      end;
    end;
    { the next pass of a loop around it }
    if (Use = fuNone) and MatchStr(P.NodeType, LOOP_NODES) and (FirstUse(P, AName) = fuRead) then Use:= fuRead;
    C:= P;
    P:= P.Parent;
  end;
  Result:= Use = fuRead;
end;

{ The value AName has at the Continue, Break or Exit AJump is read before it is written: in a finally block on the way
  out, by the next pass of the loop, or after the loop. }
function TLeastProver.ReadAfterJump(const AJump: TTSNode; const AName: string): Boolean;
var
  C: TTSNode;
  P: TTSNode;
  Word: string;
begin
  Word:= LowerCase(Txt(AJump));
  C:= AJump;
  P:= C.Parent;
  while (not P.IsNull) and not MatchStr(P.NodeType, ROUTINE_NODES) do
  begin
    if P.NodeType = 'try' then
    begin
      var Use: TFirstUse:= fuNone;
      var Passed: Boolean:= False;
      var InFinally: Boolean:= False;
      for var I: Integer:= 0 to P.ChildCount - 1 do
      begin
        if InFinally and (Use = fuNone) then Use:= FirstUse(P.Child(I), AName);
        if P.Child(I) = C then Passed:= True
        else if Passed and (P.Child(I).NodeType = 'kFinally') then InFinally:= True;
      end;
      if Use <> fuNone then Exit(Use = fuRead);
    end
    else if (Word <> JUMP_EXIT) and MatchStr(P.NodeType, LOOP_NODES) then
    begin
      if Word = JUMP_CONTINUE then
      begin
        { `until` is tested first, then the body runs again }
        var Test: TFirstUse:= if P.NodeType = 'repeat' then FirstUse(P.ChildByField('condition'), AName) else fuNone;
        if (Test = fuRead) or (FirstUse(P, AName) = fuRead) then Exit(True);
      end;
      Exit(ReadAfter(P, AName));
    end;
    C:= P;
    P:= P.Parent;
  end;
  Result:= False;
end;

{ No read outside the loop AFor sees the value its variable AName is left with: that value is undefined. An exception
  raised between the loop and the next write is not followed. }
function TLeastProver.DiesInLoop(const AFor: TTSNode; const AName: string): Boolean;
begin
  if FDies.TryGetValue(AFor.StartByte, Result) then Exit;
  FJumps.Clear;
  Result:= not ReadAfter(AFor, AName);
  { following a jump may meet further ones }
  var Followed: THashSet<string>:= THashSet<string>.Create;
  try
    var Found: Boolean:= True;
    while Result and Found do
    begin
      Found:= False;
      for var J: TPair<string, TTSNode> in FJumps.ToArray do
        if Result and Followed.Add(J.Key) then
        begin
          Found:= True;
          Result:= not ReadAfterJump(J.Value, AName);
        end;
    end;
  finally
    Followed.Free;
  end;
  FDies.Add(AFor.StartByte, Result);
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
      if not DiesInLoop(W.Node, TargetOf(W.Node.ChildByField('start').ChildByField('lhs'))) then Exit(False);
      var Down: Boolean:= False;
      for var I: Integer:= 0 to W.Node.ChildCount - 1 do
        if W.Node.Child(I).NodeType = 'kDownto' then Down:= True;
      Result:= ExprAtLeast(W.Proc, if Down then W.Node.ChildByField('end') else W.Node.ChildByField('start').ChildByField('rhs'), ALeast);
    end;
    lwPass  :
    begin
      Fn:= LowerCase(Trim(Txt(W.Node.ChildByField('entity'))));
      if ContainsStr(Fn, '.') then Exit(False);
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

function TLeastProver.VarAtLeast(const AProc: TTSNode; const AName: string; ALeast: Integer): Boolean;  // dl:ok too-many-exit-points@f246 -- REVIEWED 2026-12-24 IDXFACTS26: guard clauses, each one fail-closed reason
var
  D: TTSNode;
  S: TLeastScope;
  Key : string;
  Root: string;
  L: TList<TLeastWrite>;
  Assumed: Integer;
  P      : Integer;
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
    if S.Writes.TryGetValue(AName, L) then
    begin
      for var W: TLeastWrite in L do
        if not WriteAtLeast(W, ALeast) then Exit;
    end
    else if P < 0 then Exit;
    if (P >= 0) and (S.ByRef[P] <> 'o') and not ParamAtLeast(D, P, ALeast) then Exit;
    Result:= True;
  finally
    FVisiting.Remove(Key);
  end;
end;

function TLeastProver.BinaryValue(const AProc, N: TTSNode; ALeast: Integer): Boolean;  // dl:ok too-many-exit-points@e210 -- REVIEWED 2026-12-24 IDXFACTS26: one exit per operator
var
  L: TTSNode;
  R: TTSNode;
  Op    : string;
  OpText: string;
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
  OpText:= LowerCase(Trim(Txt(N.ChildByField('operator'))));
  if Op = 'kAdd' then  // dl:ok used-as-enum@d8bc -- REVIEWED 2026-12-24 SELFLZ26: names as they stand in the source or in the grammar, compared where they are read
  begin
    if Literal(R, K) then Exit(ExprAtLeast(AProc, L, ALeast - K));
    if Literal(L, K) then Exit(ExprAtLeast(AProc, R, ALeast - K));
    Exit(ExprAtLeast(AProc, L, 0) and ExprAtLeast(AProc, R, ALeast));
  end;
  if Op = 'kSub' then Exit(Literal(R, K) and ExprAtLeast(AProc, L, ALeast + K));
  Result:= False;
  if ALeast > 0 then Exit;
  if OpText = '*' then Exit(ExprAtLeast(AProc, L, 0) and ExprAtLeast(AProc, R, 0));
  if MatchStr(OpText, ['div', 'mod', 'shr']) then Result:= Literal(R, K) and (K >= 0) and ExprAtLeast(AProc, L, 0);
end;

function TLeastProver.CallValue(const AProc, N: TTSNode; ALeast: Integer): Boolean;
var
  Fn: string;
  Args: TTSNode;
begin
  Fn:= LowerCase(Trim(Txt(N.ChildByField('entity'))));
  Args:= N.ChildByField('args');
  if MatchStr(Fn, ['length', 'abs', 'ord', 'sizeof', 'pos', 'default']) then Exit(ALeast <= 0);
  if Fn = 'high' then Exit(ALeast <= NEGATIVE);  // dl:ok used-as-enum@e392 -- REVIEWED 2026-12-24 SELFLZ26: names as they stand in the source or in the grammar, compared where they are read
  if (not Args.IsNull) and (Args.NamedChildCount = 1) and MatchStr(Fn, INT_CASTS) then Exit(ExprAtLeast(AProc, Args.NamedChild(0), ALeast));
  if (not Args.IsNull) and (Args.NamedChildCount = PAIR_ARGS) and ((Fn = 'min') or (Fn = 'max')) then
    Exit((ExprAtLeast(AProc, Args.NamedChild(0), ALeast) and ((Fn = 'max') or ExprAtLeast(AProc, Args.NamedChild(1), ALeast)))
      or ((Fn = 'max') and ExprAtLeast(AProc, Args.NamedChild(1), ALeast)));
  Result:= (not ContainsStr(Fn, '.')) and CallAtLeast(AProc, N, Fn, IXF_RESULT, ALeast);
end;

function TLeastProver.ExprAtLeast(const AProc, E: TTSNode; ALeast: Integer): Boolean;  // dl:ok too-many-exit-points@8695 -- REVIEWED 2026-12-24 IDXFACTS26: one exit per expression shape
var
  N: TTSNode;
  P: TTSNode;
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
        if (not ContainsStr(Path, '.')) and (ScopeOf(P).Params.IndexOf(Path) < 0) and ConstOf(Path, V) then Exit(V >= ALeast);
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
  TFactProver = class(TLeastProver)  // dl:ok instability@b17a -- REVIEWED 2026-12-24 SELFLZ26: a leaf over the syntax tree: it depends on the tree types and nothing else uses its insides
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
    function MayHaveFacts: Boolean;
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

{ The routine's text or header can hold an entry at all: what the full scope is read for. }
function TFactProver.MayHaveFacts: Boolean;
var
  Head: TLeastScope;
  Flat: string;

  function Mentions(const AWords: array of string): Boolean;
  begin
    Result:= False;
    for var S: string in AWords do
      if ContainsStr(Flat, S) then Exit(True);
  end;

  { a parameter indexes something, or an integer one comes back to the caller }
  function ByParam: Boolean;
  begin
    Result:= False;
    for var I: Integer:= 0 to Head.Params.Count - 1 do
      if ContainsStr(Flat, '[' + Head.Params[I] + ']') or ((Head.ByRef[I] <> ' ') and MatchStr(Head.Types[I], INT_TYPES)) then Exit(True);
  end;

begin
  Flat:= LowerCase(Txt(FRoot)).Replace(' ', '').Replace(#13#10, '');
  if Mentions(['setlength(', 'raise']) or Mentions(LEAVERS) then Exit(True);
  Head:= TLeastScope.Create;
  try
    ReadHead(FRoot, Head);
    Result:= MatchStr(Head.ResultType, INT_TYPES) or ByParam
      or ((Head.IsFunc or (Head.Params.Count > 0)) and Mentions([':=[', ':=tarray<']));
  finally
    Head.Free;
  end;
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
  KeepP: Integer;
  KeepC: Integer;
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
      for var C: string in FCalls do Result:= Result + '&' + C;  // dl:ok concat-in-loop@74d4 -- REVIEWED 2026-12-24 IDXFACTS26: at most MAX_CALLS entries
      Exit;
    end;
  end;
end;

type
  { The size, noreturn, top and idx entries of one routine: one walk over its body's own statement list. }
  TSizeReader = class  // dl:ok high-response@57bf, instability@57bf -- REVIEWED 2026-12-24 IDXFACTS26: one reader per entry kind over one body; the count is TTSNode reads; REVIEWED 2026-12-24 SELFLZ26: a leaf over the syntax tree: it depends on the tree types and nothing else uses its insides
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
    if C > ' ' then Result:= Result + C;  // dl:ok concat-in-loop@18f8 -- REVIEWED 2026-12-24 IDXFACTS26: one short size expression
end;

{ The statements of the body's own list, wrappers with one child opened. }
function TSizeReader.Statements: TArray<TTSNode>;
var
  Block: TTSNode;
  S    : TTSNode;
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
  if FScope.Opaque then Exit;
  for var S: TTSNode in Statements do
    if (S.NodeType = 'raise') or MatchStr(Tight(if S.NodeType = 'exprCall' then S.ChildByField('entity') else S), LEAVERS) then
    begin
      if not HasWord(FBody, 'exit', High(Cardinal)) then FOut.Add('nr');
      Exit;
    end;
end;

{ `[a, b, c]` / `TArray<T>.Create(a, b, c)`: the number of elements; 0 for anything else. }
function TSizeReader.ElementCount(const ARhs: TTSNode): Integer;
var
  R   : TTSNode;
  Args: TTSNode;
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
function TSizeReader.OnlyRead(const N: TTSNode; const AName: string): Boolean;  // dl:ok too-many-exit-points@9451 -- REVIEWED 2026-12-24 IDXFACTS26: one exit per use of the name
var
  P: TTSNode;
  G: TTSNode;
begin
  if N.IsNull then Exit(True);
  if (N.NodeType = 'identifier') and SameText(Txt(N), AName) then
  begin
    P:= N.Parent;
    if P.NodeType = 'exprDot' then Exit((P.ChildByField('rhs') = N) or SameText(Txt(P.ChildByField('rhs')), 'count'));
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
  T   : string;
  Kind: string;
  Nm  : string;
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
  { the slots of the current run of SetLength statements, and their size expressions }
  Slots: TList<string>;
  Exprs: TList<string>;
  Args: TTSNode;
  Name: string;
  Slot: string;
  Sz  : string;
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
    for var S: TTSNode in Statements do  // dl:ok multiple-loop-jumps@7ff2 -- REVIEWED 2026-12-24 SELFLZ26: one early Continue per statement shape
    begin
      Slot:= '';
      if (S.NodeType = 'exprCall') and (Tight(S.ChildByField('entity')) = 'setlength') then
      begin
        Args:= S.ChildByField('args');
        if (not Args.IsNull) and (Args.NamedChildCount = PAIR_ARGS) then
        begin
          Name:= Tight(Args.NamedChild(0));
          Slot:= SlotOf(Name);
        end;
        if (Slot = '') or (CountEvents(FBody, Name) <> 1) then Continue;
        if HasWord(FBody, 'exit', S.StartByte) then Exit;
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
      if (N > 0) and (CountEvents(FBody, Name) = 1) and not HasWord(FBody, 'exit', S.StartByte) then FOut.Add('size:' + Slot + '=n.' + IntToStr(N));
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
  I: string;
  T: string;
  L: TList<TLeastWrite>;
begin
  Result:= False;
  AParam:= NEGATIVE;
  if E.NodeType <> 'identifier' then Exit;
  I:= LowerCase(Txt(E));
  if (not FScope.Writes.TryGetValue(I, L)) or (L.Count <> 1) or (L[0].Kind <> lwFor) then Exit;
  P:= E.Parent;
  while not P.IsNull do
  begin
    if P = L[0].Node then Break;
    P:= P.Parent;
  end;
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
  Param: Integer;
  K    : Integer;
  V    : Integer;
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
  Arr : string;
  Idx : string;
  Slot: string;
  Args: TTSNode;
  K: Integer;
  T: Integer;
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
    if not Prover.MayHaveFacts then Exit;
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

class function TIndexFacts.IsArrayType(const ATypeText: string): Boolean;
var
  T: string;
begin
  T:= LowerCase(Trim(ATypeText));
  Result:= StartsStr('array', T) or StartsStr('tarray', T) or (T = 'tbytes');
end;

end.