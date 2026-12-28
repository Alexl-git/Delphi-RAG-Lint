unit DRagLint.V210.NumRules;

{ 2.1 number rules. Each reads one unit's parse tree; a project index, when there is one, adds field and unit-variable types and
  the names that hide an RTL routine. Called only by DRagLint.V151.Dispatch.

  overflow-test-after-arithmetic: `A + B < A` (also <=, mirrored, and `A - B > A`) on integers. With operands narrower than the
    arithmetic the sum cannot wrap, so the test never fires; with overflow checks on the sum raises first. Silent where the unit
    turns the checks off and the operands are as wide as the sum: there the test works.
  float-loop-counter: `while X < Limit` / `until X >= Limit` where the loop only ever adds a constant step to the floating-point X
    and the step has no exact binary value. Silent for an exact step (1, 0.5, 0.25), an unknown step or start value, and a limit
    that lies clearly between two steps.
  math-argument-out-of-domain: Sqrt, Ln, Log10, Log2, LnXP1, LogN, ArcSin, ArcCos, ArcCosh, ArcTanh, Power with a constant argument
    the function is not defined for, also through a local that holds that constant on every path.
  nan-comparison: a comparison with NaN, or SameValue with NaN.
  abs-of-smallest-integer: Abs (or unary minus) of the smallest Integer / Int64, and Abs of a 32-bit hash value.
  xor-used-as-power: `2 xor N` / `10 xor N` with decimal literals.
  random-constant-range: Random(0), Random(1), RandomRange over one value.
  randomize-in-loop: Randomize inside a loop of the same routine. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: an overflow test on the result of the arithmetic that may overflow.</summary>
  RULE_OVERFLOW_TEST = 'overflow-test-after-arithmetic';
  /// <summary>Rule id: a loop that counts with a floating-point variable and an inexact step.</summary>
  RULE_FLOAT_LOOP = 'float-loop-counter';
  /// <summary>Rule id: a mathematical function called outside its domain.</summary>
  RULE_MATH_DOMAIN = 'math-argument-out-of-domain';
  /// <summary>Rule id: a comparison with NaN.</summary>
  RULE_NAN = 'nan-comparison';
  /// <summary>Rule id: Abs or negation of a value that has no positive counterpart.</summary>
  RULE_ABS_MIN = 'abs-of-smallest-integer';
  /// <summary>Rule id: xor between literals that reads as a power.</summary>
  RULE_XOR_POWER = 'xor-used-as-power';
  /// <summary>Rule id: a random call that can give one value only.</summary>
  RULE_RANDOM_RANGE = 'random-constant-range';
  /// <summary>Rule id: the generator is seeded again on every iteration.</summary>
  RULE_RANDOMIZE_LOOP = 'randomize-in-loop';

type
  /// <summary>Checker entry points of the 2.1 number rules; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV210NumRules = class
  public
    /// <summary>Declares the rules of this unit.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called once at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V210.NumRules.TV210NumRules.CheckFile"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas from its parse tree.</summary>
    /// <param name="ACtx">The file being linted; Store may be nil.</param>
    /// <returns>Findings; nil when none, when no rule of this unit is enabled or the unit does not parse.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.SysUtils
  , System.Math
  , System.StrUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , TreeSitter
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V151.CMP.Support
  , DRagLint.V210.NumFacts
  ;

const
  SEV_WARNING = 'warning';
  SEV_HINT = 'hint';
  CATEGORY = 'bug-patterns';
  N_IDENT = 'identifier';
  N_DOT = 'exprDot';
  N_BINARY = 'exprBinary';
  N_UNARY = 'exprUnary';
  N_CALL = 'exprCall';
  N_NUMBER = 'literalNumber';
  N_ASSIGN = 'assignment';
  N_ROUTINE = 'defProc';
  N_LAMBDA = 'lambda';
  N_WHILE = 'while';
  N_REPEAT = 'repeat';
  LOOPS: array[0..3] of string = ('for', 'foreach', N_WHILE, N_REPEAT);
  F_LHS = 'lhs';
  F_RHS = 'rhs';
  F_ENTITY = 'entity';
  OP_ADD = 'kAdd';
  OP_SUB = 'kSub';
  OP_NEQ = 'kNeq';
  OP_XOR = 'kXor';
  OP_LESS: array[0..1] of string = ('kLt', 'kLte');
  OP_GREATER: array[0..1] of string = ('kGt', 'kGte');
  OP_COMPARE: array[0..5] of string = ('kEq', OP_NEQ, 'kLt', 'kGt', 'kLte', 'kGte');
  OP_LOGIC: array[0..1] of string = ('kAnd', 'kOr');
  CALL_RANDOM = 'random';
  CALL_RANDOM_RANGE = 'randomrange';
  CALL_RANDOMIZE = 'randomize';
  CALL_ABS = 'abs';
  CALL_SAME_VALUE = 'samevalue';
  NAME_NAN = 'nan';
  NAN_OWNERS: array[0..7] of string = ('math', 'system.math', 'double', 'single', 'extended', 'system.double', 'system.single',
    'system.extended');
  CALL_LOGN = 'logn';
  CALL_POWER = 'power';
  DOMAIN: array[0..10] of string = ('sqrt', 'ln', 'log10', 'log2', 'lnxp1', 'arcsin', 'arccos', 'arccosh', 'arctanh', CALL_LOGN, CALL_POWER);
  TWO_ARGS: array[0..2] of string = (CALL_LOGN, CALL_POWER, CALL_RANDOM_RANGE);
  HASHES: array[0..2] of string = ('gethashcode', 'gethashvalue', 'bobjenkinshash');
  WORD_BITS = 32;
  { a step that is a multiple of 2^-20 is exact in Single as well }
  EXACT_SCALE = 1048576.0;
  { how far from a whole number of steps the limit may be and still count as hit exactly }
  ON_STEP = 0.01;
  POWER_TWO = 2;
  POWER_TEN = 10;
  { a cheap look at the text: no match, no tree walk }
  { a name starts at a word start and takes the whole word at once: on a long word (a comment line of x's) a name that may give back
    characters made the look quadratic per word }
  RX_OVERFLOW = '\b([a-z_]\w*+)\s*[+-][^;<>=]{1,80}[<>]=?\s*\(*\1\b|\b([a-z_]\w*+)\s*\)?\s*[<>]=?\s*\(*(?:\2\s*[+-]|[^;<>=]{1,80}\+\s*\2\b)';
  RX_FLOAT_LOOP = '\b(?:while|repeat)\b';
  RX_FLOAT_STEP = '\b([a-z_]\w*+)\s*:=\s*(?:\1\s*[+-]|[^;]{1,60}\+\s*\1\b)';
  RX_DOMAIN = '\b(?:sqrt|ln|log10|log2|logn|lnxp1|arcsin|arccos|arccosh|arctanh|power)\s*\(';
  RX_NAN = '\bnan\b';
  RX_ABS = '\babs\s*\(|\blow\s*\(\s*(?:integer|longint|fixedint|int32|int64)\s*\)';
  RX_XOR = '\b(?:2|10)\s+xor\s+\d';
  RX_RANDOM = '\brandom(?:range)?\s*\(';
  RX_RANDOMIZE = '\brandomize\b';

type
  { One run over one unit. }
  TNumScan = class  // dl:ok high-response@3914 -- REVIEWED 2026-12-20 RULENUM: one method per rule over one shared walk
  strict private
    FPath   : string;
    FSrc    : TBytes;
    FUnit   : TNumUnit;
    FOn     : TArray<string>;
    FOut    : TList<TLintFinding>;
    FPending: TList<TTSNode>;  { calls and negations whose verdict needs the value of a local }
    function Wants(const ARule: string): Boolean;
    procedure Emit(const ARule, ASeverity, AMessage: string; const ANode: TTSNode);
    function Report(const ARule, AMessage: string; const ANode: TTSNode; AEmit: Boolean): Boolean;
    function IsNan(const ANode: TTSNode): Boolean;
    class function DomainFault(const AName: string; const AArgs: TArray<TNumValue>): string; static;
    function CheckCall(const ACall: TTSNode; const AState: TNumState; AEmit: Boolean): Boolean;
    function CheckDomain(const ACall: TTSNode; const AName: string; const AArgs: TArray<TTSNode>; const AState: TNumState; AEmit: Boolean): Boolean;
    function CheckRandom(const ACall: TTSNode; const AName: string; const AArgs: TArray<TTSNode>; const AState: TNumState; AEmit: Boolean): Boolean;
    function CheckNegated(const ACall, AArg: TTSNode; const AState: TNumState; AEmit: Boolean): Boolean;
    function IsSmallest(const AArg: TTSNode; const AState: TNumState; out AValue: TNumValue): Boolean;
    function CheckAny(const ANode: TTSNode; const AState: TNumState; AEmit: Boolean): Boolean;
    procedure CheckHash(const ACall: TTSNode);
    function SplitOverflowTest(const ANode: TTSNode; out ASum, ASame, AOther: TTSNode): Boolean;
    procedure CheckOverflow(const ANode: TTSNode);
    procedure CheckNan(const ANode: TTSNode);
    procedure CheckXor(const ANode: TTSNode);
    procedure CheckRandomize(const ANode: TTSNode);
    procedure CheckFloatLoop(const ALoop: TTSNode);
    function StepOf(const AAssign: TTSNode; const AName: string; out AStep: TNumValue): Boolean;
    function CountsInexactly(const ALoop: TTSNode; const AName: string; out AStep: TNumValue): Boolean;
    function LimitIsSafe(const ALoop, ALimit: TTSNode; const AName: string; const AStep: TNumValue): Boolean;
    procedure Walk(const ANode: TTSNode);
    procedure KeepNamed;
    procedure CheckWithLocals;
  public
    constructor Create(const ACtx: TV151FileCtx; const ASrc: TBytes; const ARoot: TTSNode; const ARules: TArray<string>);
    destructor Destroy; override;
    function Run(const ARoot: TTSNode): TArray<TLintFinding>;
  end;

constructor TNumScan.Create(const ACtx: TV151FileCtx; const ASrc: TBytes; const ARoot: TTSNode; const ARules: TArray<string>);
begin
  inherited Create;
  FPath:= ACtx.Path;
  FSrc:= ASrc;
  FOn:= ARules;
  FUnit:= TNumUnit.Create(ACtx.Path, ASrc, ARoot, ACtx.Store);
  FOut:= TList<TLintFinding>.Create;
  FPending:= TList<TTSNode>.Create;
end;

destructor TNumScan.Destroy;
begin
  FPending.Free;
  FOut.Free;
  FUnit.Free;
  inherited;
end;

function TNumScan.Wants(const ARule: string): Boolean;
begin
  Result:= MatchStr(ARule, FOn);
end;

procedure TNumScan.Emit(const ARule, ASeverity, AMessage: string; const ANode: TTSNode);
begin
  FOut.Add(CmpFinding(FPath, ARule, ASeverity, AMessage, ANode, ANode));
end;

{ The answer of a check that runs first without and then with the locals: True, and the finding when asked for. }
function TNumScan.Report(const ARule, AMessage: string; const ANode: TTSNode; AEmit: Boolean): Boolean;
begin
  if AEmit then Emit(ARule, SEV_WARNING, AMessage, ANode);
  Result:= True;
end;

{ ---------- calls with a constant argument ---------- }

{ Why the arguments are outside the domain of AName; '' when they are not. }
class function TNumScan.DomainFault(const AName: string; const AArgs: TArray<TNumValue>): string;
begin
  var X: Double:= AArgs[0].Num;
  var LBad: Boolean:= False;
  if AName = 'sqrt' then LBad:= X < 0
  else if MatchStr(AName, ['ln', 'log10', 'log2']) then LBad:= X <= 0
  else if AName = 'lnxp1' then LBad:= X <= -1
  else if MatchStr(AName, ['arcsin', 'arccos', 'arctanh']) then LBad:= Abs(X) > 1
  else if AName = 'arccosh' then LBad:= X < 1
  else if AName = CALL_LOGN then LBad:= (X <= 0) or SameValue(X, 1) or (AArgs[1].Num <= 0)
  else if AName = CALL_POWER then LBad:= (X < 0) and not IsZero(Frac(AArgs[1].Num));
  Result:= '';
  if not LBad then Exit;
  Result:= AArgs[0].Show;
  if Length(AArgs) > 1 then Result:= Result + ', ' + AArgs[1].Show;
end;

function TNumScan.CheckDomain(const ACall: TTSNode; const AName: string; const AArgs: TArray<TTSNode>; const AState: TNumState; AEmit: Boolean): Boolean;
begin
  Result:= False;
  var LValues: TArray<TNumValue>:= nil;
  for var I: Integer:= 0 to High(AArgs) do
  begin
    var LValue: TNumValue;
    { LogN(1, X): the base alone decides }
    if not FUnit.Eval(AArgs[I], AState, LValue) then
    begin
      if (I = 0) or (AName <> CALL_LOGN) then Exit;
      LValue:= TNumValue.OfInt(1);
    end;
    LValues:= LValues + [LValue];
  end;
  var LFault: string:= DomainFault(AName, LValues);
  if (LFault = '') or FUnit.TestedBefore(ACall.ChildByField('args')) then Exit;
  Result:= Report(RULE_MATH_DOMAIN, Format('%s is not defined for this argument (%s): the call raises EInvalidOp or EZeroDivide, ' +
    'and where floating-point exceptions are masked it quietly returns NaN or an infinity',
    [CmpText(FSrc, ACall.ChildByField(F_ENTITY)), LFault]), ACall, AEmit);
end;

function TNumScan.CheckRandom(const ACall: TTSNode; const AName: string; const AArgs: TArray<TTSNode>; const AState: TNumState; AEmit: Boolean): Boolean;
begin
  Result:= False;
  var A, B: TNumValue;
  if not FUnit.Eval(AArgs[0], AState, A) or not A.IsInt then Exit;
  var LOnly: Int64:= 0;
  if AName = CALL_RANDOM then
  begin
    if (A.Int <> 0) and (A.Int <> 1) then Exit;
  end
  else
  begin
    if not FUnit.Eval(AArgs[1], AState, B) or (not B.IsInt) or (Abs(A.Num - B.Num) > 1) then Exit;
    LOnly:= Min(A.Int, B.Int);
  end;
  if FUnit.TestedBefore(ACall.ChildByField('args')) then Exit;
  Result:= Report(RULE_RANDOM_RANGE, Format('%s always returns %d: the upper bound is not part of the range, so a range of one ' +
    'value leaves nothing to choose', [CmpText(FSrc, ACall), LOnly]), ACall, AEmit);
end;

{ True when AArg is the smallest value of its own 32-bit or 64-bit type. }
function TNumScan.IsSmallest(const AArg: TTSNode; const AState: TNumState; out AValue: TNumValue): Boolean;
begin
  Result:= FUnit.Eval(AArg, AState, AValue) and AValue.IsInt;
  if not Result then Exit;
  if AValue.Int = Low(Int64) then Exit;
  if AValue.Int <> Low(Integer) then Exit(False);
  { the 32-bit minimum is harmless in an Int64: the type of the argument decides }
  var LNode: TTSNode:= TNumUnit.Unwrap(AArg);
  var LType: string:= FUnit.TypeOf(LNode);
  if (LNode.NodeType = N_CALL) and (Length(TNumUnit.ArgsOf(LNode)) = 1) then LType:= FUnit.Txt(TNumUnit.ArgsOf(LNode)[0]);
  Result:= TNumUnit.IntShapeOf(LType).Bits = WORD_BITS;
end;

function TNumScan.CheckNegated(const ACall, AArg: TTSNode; const AState: TNumState; AEmit: Boolean): Boolean;
begin
  var LValue: TNumValue;
  Result:= IsSmallest(AArg, AState, LValue) and not FUnit.TestedBefore(AArg);
  if Result then
    Result:= Report(RULE_ABS_MIN, Format('%s stays negative: %s is the smallest value of its type and has no positive counterpart ' +
      '(CWE-190)', [CmpText(FSrc, ACall), LValue.Show]), ACall, AEmit);
end;

procedure TNumScan.CheckHash(const ACall: TTSNode);
begin
  var LArg: TTSNode:= TNumUnit.Unwrap(TNumUnit.ArgsOf(ACall)[0]);
  if LArg.NodeType = N_CALL then LArg:= LArg.ChildByField(F_ENTITY);
  if LArg.NodeType = N_DOT then LArg:= LArg.ChildByField(F_RHS);
  if LArg.IsNull or not MatchStr(FUnit.Txt(LArg), HASHES) or (FUnit.RtlName(ACall.ChildByField(F_ENTITY)) = '') then Exit;
  Emit(RULE_ABS_MIN, SEV_WARNING, Format('Abs of a hash value can stay negative: a hash may be Low(Integer), which has no positive ' +
    'counterpart (CWE-190). Take (%s and MaxInt), or Abs of the remainder', [CmpText(FSrc, TNumUnit.ArgsOf(ACall)[0])]), ACall);
end;

function TNumScan.CheckCall(const ACall: TTSNode; const AState: TNumState; AEmit: Boolean): Boolean;
begin
  Result:= False;
  var LEntity: TTSNode:= ACall.ChildByField(F_ENTITY);
  var LArgs: TArray<TTSNode>:= TNumUnit.ArgsOf(ACall);
  if LEntity.IsNull or not InRange(Length(LArgs), 1, 2) then Exit;
  var LName: string:= CmpLeaf(FUnit.Txt(LEntity));
  var LWanted: Integer:= if MatchStr(LName, TWO_ARGS) then 2 else 1;
  if Length(LArgs) <> LWanted then Exit;
  if Wants(RULE_MATH_DOMAIN) and MatchStr(LName, DOMAIN) then
    Result:= (FUnit.RtlName(LEntity) <> '') and CheckDomain(ACall, LName, LArgs, AState, AEmit)
  else if Wants(RULE_RANDOM_RANGE) and MatchStr(LName, [CALL_RANDOM, CALL_RANDOM_RANGE]) then
    Result:= (FUnit.RtlName(LEntity) <> '') and CheckRandom(ACall, LName, LArgs, AState, AEmit)
  else if Wants(RULE_ABS_MIN) and (LName = CALL_ABS) then
    Result:= (FUnit.RtlName(LEntity) <> '') and CheckNegated(ACall, LArgs[0], AState, AEmit);
end;

function TNumScan.CheckAny(const ANode: TTSNode; const AState: TNumState; AEmit: Boolean): Boolean;
begin
  Result:= if ANode.NodeType = N_UNARY then CheckNegated(ANode, ANode.ChildByField('operand'), AState, AEmit)
    else CheckCall(ANode, AState, AEmit);
end;

{ ---------- overflow test ---------- }

{ Splits `A + B < A` / `A < A - B` and their mirrored forms: ASum the arithmetic, ASame the operand it is compared with,
  AOther its second operand. }
function TNumScan.SplitOverflowTest(const ANode: TTSNode; out ASum, ASame, AOther: TTSNode): Boolean;
begin
  Result:= False;
  ASum:= Default(TTSNode);
  ASame:= ASum;
  AOther:= ASum;
  var LLess: Boolean:= MatchStr(TNumUnit.OperatorOf(ANode), OP_LESS);
  if not (LLess or MatchStr(TNumUnit.OperatorOf(ANode), OP_GREATER)) then Exit;
  var LSmall: TTSNode:= TNumUnit.Unwrap(ANode.ChildByField(if LLess then F_LHS else F_RHS));
  var LLarge: TTSNode:= TNumUnit.Unwrap(ANode.ChildByField(if LLess then F_RHS else F_LHS));
  if LSmall.IsNull or LLarge.IsNull then Exit;
  var LAdds: Boolean:= (LSmall.NodeType = N_BINARY) and (TNumUnit.OperatorOf(LSmall) = OP_ADD);
  if not LAdds and not ((LLarge.NodeType = N_BINARY) and (TNumUnit.OperatorOf(LLarge) = OP_SUB)) then Exit;
  ASum:= if LAdds then LSmall else LLarge;
  ASame:= if LAdds then LLarge else LSmall;
  var LLeft: TTSNode:= TNumUnit.Unwrap(ASum.ChildByField(F_LHS));
  var LRight: TTSNode:= TNumUnit.Unwrap(ASum.ChildByField(F_RHS));
  var LIsLeft: Boolean:= FUnit.Txt(LLeft) = FUnit.Txt(ASame);
  AOther:= if LIsLeft then LRight else LLeft;
  Result:= LIsLeft or (LAdds and (FUnit.Txt(LRight) = FUnit.Txt(ASame)));
end;

procedure TNumScan.CheckOverflow(const ANode: TTSNode);
begin
  var LSum, LSame, LOther: TTSNode;
  if not SplitOverflowTest(ANode, LSum, LSame, LOther) then Exit;
  var A: TIntShape:= TNumUnit.IntShapeOf(FUnit.TypeOf(LSame));
  if A.Bits = 0 then Exit;
  var LLiteral: Boolean:= LOther.NodeType = N_NUMBER;
  var B: TIntShape:= if LLiteral then A else TNumUnit.IntShapeOf(FUnit.TypeOf(LOther));
  if B.Bits = 0 then Exit;
  var LNarrow: Boolean:= InRange(A.Bits, 1, WORD_BITS - 1);
  if LNarrow and not InRange(B.Bits, 1, WORD_BITS - 1) then Exit;
  { a 32-bit operand beside a wider one, or beside one of the other sign that it cannot hold, is computed in 64 bits }
  var LWidened: Boolean:= (A.Bits = WORD_BITS) and ((B.Bits > WORD_BITS) or ((B.Signed <> A.Signed) and (B.Signed or (B.Bits = WORD_BITS))));
  var LShown: string:= CmpText(FSrc, LSum);
  if LNarrow or LWidened then
    Emit(RULE_OVERFLOW_TEST, SEV_WARNING, Format('This overflow test is never true for operands that are not negative: %s is computed in ' +
      '%d bits, wider than %s, so it cannot wrap. Compare with the limit of the type instead (CWE-190)',
      [LShown, if LNarrow then WORD_BITS else WORD_BITS * 2, CmpText(FSrc, LSame)]), ANode)
  else
    case FUnit.OverflowChecksAt(ANode) of
      ocOn: Emit(RULE_OVERFLOW_TEST, SEV_WARNING, Format('The test comes after the arithmetic: overflow checks are on here, so %s raises ' +
        'EIntOverflow before the comparison runs. Test the operands first (CWE-190)', [LShown]), ANode);
      ocUnknown: Emit(RULE_OVERFLOW_TEST, SEV_WARNING, Format('The test comes after the arithmetic: in a build with overflow checks on, %s ' +
        'raises EIntOverflow before the comparison runs. Test the operands first, or switch the checks off around it with {$Q-} (CWE-190)',
        [LShown]), ANode);
    end;
end;

{ ---------- NaN ---------- }

function TNumScan.IsNan(const ANode: TTSNode): Boolean;
begin
  var LNode: TTSNode:= TNumUnit.Unwrap(ANode);
  if (not LNode.IsNull) and (LNode.NodeType = N_UNARY) then LNode:= TNumUnit.Unwrap(LNode.ChildByField('operand'));
  Result:= False;
  if LNode.IsNull then Exit;
  if LNode.NodeType = N_DOT then
    Result:= (FUnit.Txt(LNode.ChildByField(F_RHS)) = NAME_NAN) and MatchStr(FUnit.Txt(LNode.ChildByField(F_LHS)), NAN_OWNERS)
  else if FUnit.Txt(LNode) = NAME_NAN then
    Result:= FUnit.RtlName(LNode) <> '';
end;

procedure TNumScan.CheckNan(const ANode: TTSNode);
begin
  var LAnswer: string:= 'False';
  if ANode.NodeType = N_CALL then
  begin
    var LArgs: TArray<TTSNode>:= TNumUnit.ArgsOf(ANode);
    if (Length(LArgs) < 2) or (FUnit.RtlName(ANode.ChildByField(F_ENTITY)) <> CALL_SAME_VALUE) or not (IsNan(LArgs[0]) or IsNan(LArgs[1])) then Exit;
  end
  else
  begin
    var LOp: string:= TNumUnit.OperatorOf(ANode);
    if not MatchStr(LOp, OP_COMPARE) or not (IsNan(ANode.ChildByField(F_LHS)) or IsNan(ANode.ChildByField(F_RHS))) then Exit;
    if LOp = OP_NEQ then LAnswer:= 'True';
  end;
  Emit(RULE_NAN, SEV_WARNING, Format('%s is always %s: NaN is not equal to anything, not even to itself. Use IsNan', [CmpText(FSrc, ANode), LAnswer]), ANode);
end;

{ ---------- xor ---------- }

procedure TNumScan.CheckXor(const ANode: TTSNode);
begin
  if TNumUnit.OperatorOf(ANode) <> OP_XOR then Exit;
  var LLeft: TTSNode:= TNumUnit.Unwrap(ANode.ChildByField(F_LHS));
  var LRight: TTSNode:= TNumUnit.Unwrap(ANode.ChildByField(F_RHS));
  if (LLeft.NodeType <> N_NUMBER) or (LRight.NodeType <> N_NUMBER) then Exit;
  { $2 xor $8 is written as a bit mask }
  if FUnit.Txt(LLeft).StartsWith('$') or FUnit.Txt(LRight).StartsWith('$') then Exit;
  var A, B: Int64;
  if not CmpIntLiteral(FUnit.Txt(LLeft), A) or not CmpIntLiteral(FUnit.Txt(LRight), B) then Exit;
  if (A <> POWER_TWO) and (A <> POWER_TEN) then Exit;
  Emit(RULE_XOR_POWER, SEV_WARNING, Format('%s is %d: xor is the bitwise exclusive or, not a power. Write %s for the power',
    [CmpText(FSrc, ANode), A xor B, if A = POWER_TWO then Format('1 shl %d', [B]) else Format('IntPower(10, %d)', [B])]), ANode);
end;

{ ---------- random ---------- }

procedure TNumScan.CheckRandomize(const ANode: TTSNode);
begin
  if FUnit.RtlName(ANode) <> CALL_RANDOMIZE then Exit;
  var LUp: TTSNode:= ANode.Parent;
  while not LUp.IsNull do
  begin
    var LKind: string:= LUp.NodeType;
    if (LKind = N_ROUTINE) or (LKind = N_LAMBDA) then Exit;
    if MatchStr(LKind, LOOPS) then
    begin
      Emit(RULE_RANDOMIZE_LOOP, SEV_HINT, 'Randomize inside a loop: each pass restarts the generator from the clock, so the numbers follow the ' +
        'clock and not the generator. Call it once, at program start', ANode);
      Exit;
    end;
    LUp:= LUp.Parent;
  end;
end;

{ ---------- floating-point loop counter ---------- }

{ The step of `X := X + step`, `X := step + X` or `X := X - step` (negative). }
function TNumScan.StepOf(const AAssign: TTSNode; const AName: string; out AStep: TNumValue): Boolean;
begin
  Result:= False;
  AStep:= Default(TNumValue);
  var LSum: TTSNode:= TNumUnit.Unwrap(AAssign.ChildByField(F_RHS));
  if LSum.IsNull or (LSum.NodeType <> N_BINARY) then Exit;
  var LOp: string:= TNumUnit.OperatorOf(LSum);
  var LStep: TTSNode;
  if MatchStr(LOp, [OP_ADD, OP_SUB]) and (FUnit.Txt(LSum.ChildByField(F_LHS)) = AName) then LStep:= LSum.ChildByField(F_RHS)
  else if (LOp = OP_ADD) and (FUnit.Txt(LSum.ChildByField(F_RHS)) = AName) then LStep:= LSum.ChildByField(F_LHS)
  else Exit;
  Result:= FUnit.Eval(LStep, Default(TNumState), AStep) and (AStep.Num <> 0);
  if Result and (LOp = OP_SUB) then AStep:= TNumValue.OfNum(-AStep.Num);
end;

{ True when every assignment to AName inside ALoop adds a constant step, at least one of them not exact in binary. }
function TNumScan.CountsInexactly(const ALoop: TTSNode; const AName: string; out AStep: TNumValue): Boolean;
var
  LInexact, LOnlySteps: Boolean;
  LFound: TNumValue;

  procedure Scan(const ANode: TTSNode);
  begin
    if MatchStr(ANode.NodeType, [N_ROUTINE, N_LAMBDA]) then Exit;
    if (ANode.NodeType = N_ASSIGN) and (FUnit.Txt(ANode.ChildByField(F_LHS)) = AName) then
    begin
      var LStep: TNumValue;
      if not StepOf(ANode, AName, LStep) then LOnlySteps:= False
      else if Frac(LStep.Num * EXACT_SCALE) <> 0 then
      begin
        LInexact:= True;
        LFound:= LStep;
      end;
    end;
    for var I: Integer:= 0 to ANode.NamedChildCount - 1 do Scan(ANode.NamedChild(I));
  end;

begin
  LInexact:= False;
  LOnlySteps:= True;
  Scan(ALoop);
  AStep:= LFound;
  Result:= LInexact and LOnlySteps;
end;

{ True when the rounding cannot change the number of passes: the limit lies between two steps, or carries a margin. Also True
  when the variable does not start at a constant: while A > Pi do A := A - 2 * Pi brings an angle into range, it does not count. }
function TNumScan.LimitIsSafe(const ALoop, ALimit: TTSNode; const AName: string; const AStep: TNumValue): Boolean;
var
  LStart: TNumValue;
  LHasStart: Boolean;

  { The value of the last assignment to AName before the loop, in source order. }
  procedure LastStart(const ANode: TTSNode);
  begin
    if ANode.StartByte >= ALoop.StartByte then Exit;
    if (ANode.NodeType = N_ASSIGN) and (FUnit.Txt(ANode.ChildByField(F_LHS)) = AName) then
      LHasStart:= FUnit.Eval(ANode.ChildByField(F_RHS), Default(TNumState), LStart);
    for var I: Integer:= 0 to ANode.NamedChildCount - 1 do LastStart(ANode.NamedChild(I));
  end;

begin
  LHasStart:= False;
  var LRoutine: TTSNode:= TNumUnit.RoutineOf(ALoop);
  if not LRoutine.IsNull then LastStart(LRoutine);
  if not LHasStart then Exit(True);
  var LLimit: TNumValue;
  { a computed limit may already hold the margin (Last + Step / 2) }
  if not FUnit.Eval(ALimit, Default(TNumState), LLimit) then
    Exit(TNumUnit.Unwrap(ALimit).NodeType = N_BINARY);
  var LSteps: Double:= (LLimit.Num - LStart.Num) / AStep.Num;
  Result:= Abs(LSteps - Round(LSteps)) > ON_STEP;
end;

procedure TNumScan.CheckFloatLoop(const ALoop: TTSNode);

  function Try1(const AName, ALimit: TTSNode): Boolean;
  begin
    Result:= False;
    var LVar: TTSNode:= TNumUnit.Unwrap(AName);
    if LVar.IsNull or (LVar.NodeType <> N_IDENT) or not TNumUnit.IsFloatType(FUnit.TypeOf(LVar)) then Exit;
    var LStep: TNumValue;
    if not CountsInexactly(ALoop, FUnit.Txt(LVar), LStep) or LimitIsSafe(ALoop, ALimit, FUnit.Txt(LVar), LStep) then Exit;
    Emit(RULE_FLOAT_LOOP, SEV_WARNING, Format('The loop counts with the floating-point variable %s in steps of %s, a value with no exact ' +
      'binary form: the rounding errors add up and the loop can run one pass too many or too few. Count with an integer and compute %0:s from it',
      [CmpText(FSrc, LVar), LStep.Show]), ALoop.Child(0));
    Result:= True;
  end;

  function Search(const ACond: TTSNode): Boolean;
  begin
    Result:= False;
    var LCond: TTSNode:= TNumUnit.Unwrap(ACond);
    if LCond.IsNull or (LCond.NodeType <> N_BINARY) then Exit;
    var LLeft: TTSNode:= LCond.ChildByField(F_LHS);
    var LRight: TTSNode:= LCond.ChildByField(F_RHS);
    if MatchStr(TNumUnit.OperatorOf(LCond), OP_LOGIC) then Result:= Search(LLeft) or Search(LRight)
    else if MatchStr(TNumUnit.OperatorOf(LCond), OP_COMPARE) then Result:= Try1(LLeft, LRight) or Try1(LRight, LLeft);
  end;

begin
  Search(ALoop.ChildByField('condition'));
end;

{ ---------- the walk ---------- }

procedure TNumScan.Walk(const ANode: TTSNode);
begin
  var LKind: string:= ANode.NodeType;
  if LKind = N_CALL then
  begin
    if not CheckCall(ANode, Default(TNumState), True) then FPending.Add(ANode);
    if Wants(RULE_ABS_MIN) and (Length(TNumUnit.ArgsOf(ANode)) = 1) and (FUnit.Txt(ANode.ChildByField(F_ENTITY)) = CALL_ABS) then CheckHash(ANode);
    if Wants(RULE_NAN) then CheckNan(ANode);
  end
  else if LKind = N_BINARY then
  begin
    if Wants(RULE_OVERFLOW_TEST) then CheckOverflow(ANode);
    if Wants(RULE_NAN) then CheckNan(ANode);
    if Wants(RULE_XOR_POWER) then CheckXor(ANode);
  end
  else if (LKind = N_UNARY) and Wants(RULE_ABS_MIN) and (TNumUnit.OperatorOf(ANode) = OP_SUB) then
    FPending.Add(ANode)
  else if ((LKind = N_WHILE) or (LKind = N_REPEAT)) and Wants(RULE_FLOAT_LOOP) then
    CheckFloatLoop(ANode)
  else if (LKind = N_IDENT) and Wants(RULE_RANDOMIZE_LOOP) and (FUnit.Txt(ANode) = CALL_RANDOMIZE) then
    CheckRandomize(if ANode.Parent.NodeType = N_DOT then ANode.Parent else ANode);
  for var I: Integer:= 0 to ANode.NamedChildCount - 1 do Walk(ANode.NamedChild(I));
end;

function TNumScan.Run(const ARoot: TTSNode): TArray<TLintFinding>;
begin
  Walk(ARoot);
  KeepNamed;
  if FPending.Count > 0 then CheckWithLocals;
  Result:= FOut.ToArray;
end;

{ Drops the pending nodes the locals cannot help. }
procedure TNumScan.KeepNamed;
begin
  { only a call or negation that names something can gain from the locals }
  for var I: Integer:= FPending.Count - 1 downto 0 do
  begin
    var LNode: TTSNode:= FPending[I];
    var LName: string:= CmpLeaf(FUnit.Txt(LNode.ChildByField(F_ENTITY)));
    var LKeep: Boolean:= if LNode.NodeType = N_UNARY then TNumUnit.Unwrap(LNode.ChildByField('operand')).NodeType = N_IDENT
      else MatchStr(LName, DOMAIN) or MatchStr(LName, [CALL_RANDOM, CALL_RANDOM_RANGE, CALL_ABS]);
    if not LKeep then FPending.Delete(I);
  end;
end;

{ The pending nodes once more, with the constants the locals hold. A node the flow graph holds twice (a finally block) is
  reported once, and only when every copy agrees. }
procedure TNumScan.CheckWithLocals;
begin
  var LCaught: TDictionary<Integer, TLintFinding>:= TDictionary<Integer, TLintFinding>.Create;
  try
    var LBad: TArray<TTSNode>:= NumFlowFilter(FUnit, FSrc, FPending.ToArray,
      function(const ANode: TTSNode; const AState: TNumState): Boolean
      begin
        Result:= CheckAny(ANode, AState, True);
        if Result then LCaught.AddOrSetValue(Integer(ANode.StartByte), FOut.ExtractAt(FOut.Count - 1));
      end);
    for var LNode: TTSNode in LBad do FOut.Add(LCaught[Integer(LNode.StartByte)]);
  finally
    LCaught.Free;
  end;
end;

{ TV210NumRules }

class procedure TV210NumRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_OVERFLOW_TEST, CATEGORY, SEV_WARNING, 'An overflow test on the result of the arithmetic (`A + B < A`): it never ' +
    'fires when the sum is wider than the operands, and with overflow checks on the sum raises first'));
  ADecls.Add(V151Rule(RULE_FLOAT_LOOP, CATEGORY, SEV_WARNING, 'A while / repeat loop that counts with a floating-point variable and a step ' +
    'with no exact binary value (0.1)'));
  ADecls.Add(V151Rule(RULE_MATH_DOMAIN, CATEGORY, SEV_WARNING, 'Sqrt, Ln, Log10, ArcSin and similar with a constant argument the function is ' +
    'not defined for, also through a local that always holds it'));
  ADecls.Add(V151Rule(RULE_NAN, CATEGORY, SEV_WARNING, 'A comparison with NaN, whose answer is always the same; use IsNan'));
  ADecls.Add(V151Rule(RULE_ABS_MIN, CATEGORY, SEV_WARNING, 'Abs or negation of the smallest integer, and Abs of a hash value: the result ' +
    'stays negative'));
  ADecls.Add(V151Rule(RULE_XOR_POWER, CATEGORY, SEV_WARNING, '`2 xor 8` or `10 xor 3` where a power was meant'));
  ADecls.Add(V151Rule(RULE_RANDOM_RANGE, CATEGORY, SEV_WARNING, 'Random(0), Random(1) or RandomRange over one value: the result is always ' +
    'the same'));
  ADecls.Add(V151Rule(RULE_RANDOMIZE_LOOP, CATEGORY, SEV_HINT, 'Randomize inside a loop'));
end;

class function TV210NumRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
var
  LText: string;
  LRules: TArray<string>;

  { Adds the rule when it is enabled and the text holds a shape it could report. }
  procedure Ask(const ARule, APattern: string);
  begin
    if (SameText(ACtx.NarrowRule, ARule) or ACtx.Cfg.IsEnabled(ARule)) and ACtx.Wants(ARule) and TRegEx.IsMatch(LText, APattern) then
      LRules:= LRules + [ARule];
  end;

begin
  Result:= nil;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  LText:= TNumUnit.TextOf(LParsed.Src);
  LRules:= nil;
  Ask(RULE_OVERFLOW_TEST, RX_OVERFLOW);
  if TRegEx.IsMatch(LText, RX_FLOAT_STEP) then Ask(RULE_FLOAT_LOOP, RX_FLOAT_LOOP);
  Ask(RULE_MATH_DOMAIN, RX_DOMAIN);
  Ask(RULE_NAN, RX_NAN);
  Ask(RULE_ABS_MIN, RX_ABS);
  Ask(RULE_XOR_POWER, RX_XOR);
  Ask(RULE_RANDOM_RANGE, RX_RANDOM);
  Ask(RULE_RANDOMIZE_LOOP, RX_RANDOMIZE);
  if LRules = nil then Exit;
  var LScan: TNumScan:= TNumScan.Create(ACtx, LParsed.Src, LParsed.Tree.RootNode, LRules);
  try
    Result:= LScan.Run(LParsed.Tree.RootNode);
  finally
    LScan.Free;
  end;
end;

end.
