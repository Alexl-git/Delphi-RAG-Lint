unit DRagLint.V290.TickCount;

{ gettickcount-wraparound. GetTickCount starts again at zero after 49.7 days. The difference of two readings survives that, because
  32-bit arithmetic wraps the same way; these shapes do not:
    a comparison   -- GetTickCount > Deadline, Started < Ended: the older reading may be the larger number
    a sum          -- Deadline := GetTickCount + 500: the deadline itself may start again at zero
    a wide store   -- a reading kept in an Int64: the difference is then computed in 64 bits and does not wrap back
    a difference   -- only where overflow checks are on: it raises EIntOverflow instead of wrapping
    a mixed difference -- a Cardinal minus an Integer that holds a reading, compared or kept in an Int64: Delphi computes it in 64 bits,
                      and from 24.8 days on the Integer is negative, so the result is 4294967296 too large
  Silent for a sum that is only subtracted from later (Integer(GetTickCount - Deadline) >= 0 is right), for a seed, for a comparison
  with a constant or with the variable whose sum is reported, for a sum in a variable of this unit that no comparison names, and in
  code that handles the restart itself: a routine that names High(Cardinal), or (Tick - Start >= Wait) or (Tick < Start). }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: a tick count is used in a way that goes wrong when the counter starts again.</summary>
  RULE_TICK_WRAP = 'gettickcount-wraparound';

/// <summary>Finds the uses of GetTickCount that go wrong when the counter starts again at zero.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>The findings in source order of each shape; nil for a unit that does not name GetTickCount or declares its own.</returns>
/// <remarks>A deadline that is reported where it is computed is not reported again where it is compared. Whether overflow checks are on
/// comes from the last directive above the place, else from the active configuration of the project that owns the file.</remarks>
function CheckTickCount(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Project.DefineProfile
  , DRagLint.V210.NumFacts
  ;

const
  N_BINARY = 'exprBinary';
  N_ASSIGN = 'assignment';
  N_CALL   = 'exprCall';
  N_IDENT  = 'identifier';
  N_DOT    = 'exprDot';
  N_INLINE = 'varAssignDef';
  F_LHS    = 'lhs';
  F_RHS    = 'rhs';
  F_ENTITY = 'entity';
  F_NAME   = 'name';
  OP_ADD   = 'kAdd';
  OP_SUB   = 'kSub';
  TICK_NAME = 'gettickcount';
  SEED_NAME = 'seed';
  OVERFLOW_SWITCH = 'q';
  READING_TEXTS: array[0..5] of string = ('gettickcount', 'gettickcount()', 'windows.gettickcount', 'windows.gettickcount()',
    'winapi.windows.gettickcount', 'winapi.windows.gettickcount()');
  CAST_NAMES   : array[0..8] of string = ('cardinal', 'dword', 'longword', 'integer', 'longint', 'int64', 'uint64', 'uint32', 'int32');
  WIDE_TYPES   : array[0..1] of string = ('int64', 'uint64');
  UNSIGNED_32  : array[0..4] of string = ('cardinal', 'dword', 'longword', 'uint32', 'fixeduint');
  SIGNED_32    : array[0..3] of string = ('integer', 'longint', 'int32', 'fixedint');
  ORDER_TESTS  : array[0..3] of string = ('kLt', 'kLte', 'kGt', 'kGte');
  ALL_TESTS    : array[0..5] of string = ('kLt', 'kLte', 'kGt', 'kGte', 'kEq', 'kNeq');
  { a routine that names the largest tick count handles the restart itself }
  RESTART_WORDS: array[0..6] of string = ('high(cardinal)', 'high(dword)', 'high(longword)', 'maxdword', 'maxlongword', '$ffffffff', '4294967295');
  MAX_TICK = 4294967295.0;
  MSG_COMPARE = '%s compares tick counts: GetTickCount starts again at zero after 49.7 days, and then the older reading is the larger ' +
    'number. Compare the difference (GetTickCount - Start >= Limit), or use GetTickCount64 for both';
  MSG_SUM = '%s may start again at zero: GetTickCount wraps after 49.7 days, and a comparison with this sum is then wrong. Keep the start ' +
    'and compare the difference (GetTickCount - Start >= Limit), or use GetTickCount64';
  MSG_WIDE = '%s is a 64-bit variable, so a difference with this reading does not wrap back when GetTickCount starts again at zero ' +
    'after 49.7 days. Use GetTickCount64 for every reading';
  MSG_CHECKED = 'Overflow checks are on here: when GetTickCount starts again at zero after 49.7 days, %s raises EIntOverflow. Use ' +
    'GetTickCount64, or switch the checks off around it with {$Q-}';
  MSG_MIXED = '%s is computed in 64 bits, because one side is a Cardinal and the other an Integer: once Windows runs for 24.8 days the ' +
    'Integer is negative and the difference is 4294967296 too large. Declare both as Cardinal, or use GetTickCount64 for every reading';

type
  { What is known of one variable. }
  TTickUse = record
    Reading   : Boolean;  { every value it gets is a reading (or 0) }
    Sum       : Boolean;  { it gets a reading plus something }
    Subtracted: Boolean;  { it is an operand of a subtraction }
    Tested    : Boolean;  { it is an operand of a comparison }
  end;

  TTickScan = class
  strict private
    FUnit    : TBugShapeUnit;
    FNumbers : TNumUnit;
    FUses    : TDictionary<string, TTickUse>;
    FReported: TDictionary<string, Boolean>;  { deadlines reported where they are computed }
    FFound   : TList<TLintFinding>;
    function VarKey(const ANode: TTSNode): string;
    class function Target(const AAssign: TTSNode): TTSNode; static;
    function Bare(const ANode: TTSNode): TTSNode;
    function IsReading(const ANode: TTSNode): Boolean;
    function IsSum(const ANode: TTSNode): Boolean;
    function UseOf(const ANode: TTSNode): TTickUse;
    function IsTick(const ANode: TTSNode): Boolean;
    function IsFixed(const ANode: TTSNode): Boolean;
    function HandlesRestart(const ANode: TTSNode): Boolean;
    function BesideDifference(const ATest: TTSNode): Boolean;
    function ChecksAreOn(const ANode: TTSNode): Boolean;
    function IsUnsigned(const ANode: TTSNode): Boolean;
    function IsSigned(const ANode: TTSNode): Boolean;
    function KeepsWideResult(const ANode: TTSNode): Boolean;
    procedure ReadUses;
    procedure Report(const ANode: TTSNode; const AMessage: string; const AShown: TTSNode);
    procedure CheckStore(const AAssign: TTSNode);
    procedure CheckOrder(const ATest: TTSNode);
    procedure CheckDifference(const ANode: TTSNode);
  public
    constructor Create(AUnit: TBugShapeUnit);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

constructor TTickScan.Create(AUnit: TBugShapeUnit);
begin
  inherited Create;
  FUnit:= AUnit;
  var LParsed: TParsedFile:= TAstParseCache.Get(AUnit.Ctx.Path);
  FNumbers:= TNumUnit.Create(AUnit.Ctx.Path, LParsed.Src, LParsed.Tree.RootNode, AUnit.Ctx.Store);
  FUses:= TDictionary<string, TTickUse>.Create;
  FReported:= TDictionary<string, Boolean>.Create;
  FFound:= TList<TLintFinding>.Create;
end;

destructor TTickScan.Destroy;
begin
  FFound.Free;
  FReported.Free;
  FUses.Free;
  FNumbers.Free;
  inherited Destroy;
end;

{ Name of a variable for FUses: a local with its routine, everything else by its text without `Self.`; '' for what is no variable. }
function TTickScan.VarKey(const ANode: TTSNode): string;
begin
  if ANode.IsNull or not MatchStr(ANode.NodeType, [N_IDENT, N_DOT]) then Exit('');
  Result:= FUnit.Key(ANode);
  if Result.StartsWith('self.') then Result:= Copy(Result, Length('self.') + 1, MaxInt);
  if FUnit.IsLocalName(ANode) then Result:= UIntToStr(TBugShapeUnit.OuterRoutine(ANode).StartByte) + '|' + Result;
end;

{ The variable an assignment writes; for `var X := ...` its name. }
class function TTickScan.Target(const AAssign: TTSNode): TTSNode;
begin
  Result:= AAssign.ChildByField(F_LHS);
  if (not Result.IsNull) and (Result.NodeType = N_INLINE) then Result:= Result.NamedChild(1);
  if (not Result.IsNull) and (Result.NodeType <> N_IDENT) and (Result.NodeType <> N_DOT) then Result:= Default(TTSNode);
end;

{ The expression without parentheses and integer casts. }
function TTickScan.Bare(const ANode: TTSNode): TTSNode;
begin
  Result:= TBugShapeUnit.Strip(ANode);
  while (not Result.IsNull) and (Result.NodeType = N_CALL) and (TBugShapeUnit.ArgCount(Result) = 1)
    and MatchStr(FUnit.Key(Result.ChildByField(F_ENTITY)), CAST_NAMES) do
    Result:= TBugShapeUnit.Strip(TBugShapeUnit.Arg(Result, 0));
end;

function TTickScan.IsReading(const ANode: TTSNode): Boolean;
begin
  var LNode: TTSNode:= Bare(ANode);
  Result:= (not LNode.IsNull) and MatchStr(FUnit.Key(LNode), READING_TEXTS) and not FUnit.IsLocalName(LNode);
end;

function TTickScan.UseOf(const ANode: TTSNode): TTickUse;
begin
  if not FUses.TryGetValue(VarKey(Bare(ANode)), Result) then Result:= Default(TTickUse);
end;

{ True for a reading plus something else. }
function TTickScan.IsSum(const ANode: TTSNode): Boolean;
begin
  var LNode: TTSNode:= Bare(ANode);
  if LNode.IsNull or (TBugShapeUnit.Op(LNode) <> OP_ADD) then Exit(False);
  for var LField: string in [F_LHS, F_RHS] do
  begin
    var LSide: TTSNode:= LNode.ChildByField(LField);
    if IsReading(LSide) or UseOf(LSide).Reading or IsSum(LSide) then Exit(True);
  end;
  Result:= False;
end;

{ True for a reading, a sum with one, and a variable that holds either. }
function TTickScan.IsTick(const ANode: TTSNode): Boolean;
begin
  var LUse: TTickUse:= UseOf(ANode);
  Result:= LUse.Reading or LUse.Sum or IsReading(ANode) or IsSum(ANode);
end;

{ True for a constant. }
function TTickScan.IsFixed(const ANode: TTSNode): Boolean;
var
  LValue: Extended;
begin
  var LNode: TTSNode:= Bare(ANode);
  Result:= FUnit.ConstValue(LNode, LValue) or FUnit.IsConstantName(LNode);
end;

function TTickScan.HandlesRestart(const ANode: TTSNode): Boolean;
begin
  var LRoutine: TTSNode:= TBugShapeUnit.OuterRoutine(ANode);
  if LRoutine.IsNull then Exit(False);
  var LText: string:= FUnit.Key(LRoutine);
  Result:= False;
  for var LWord: string in RESTART_WORDS do
    if LText.Contains(LWord) then Exit(True);
end;

{ (Tick - Start >= Wait) or (Tick < Start): the comparison is the test for the restart. }
function TTickScan.BesideDifference(const ATest: TTSNode): Boolean;
begin
  var LTop: TTSNode:= ATest;
  while (not LTop.Parent.IsNull) and MatchStr(LTop.Parent.NodeType, [N_BINARY, 'exprParens']) do LTop:= LTop.Parent;
  var LLeft: string:= FUnit.Key(ATest.ChildByField(F_LHS));
  var LRight: string:= FUnit.Key(ATest.ChildByField(F_RHS));
  var LText: string:= FUnit.Key(LTop);
  Result:= LText.Contains(LLeft + '-' + LRight) or LText.Contains(LRight + '-' + LLeft);
end;

function TTickScan.ChecksAreOn(const ANode: TTSNode): Boolean;
begin
  var LState: TOverflowChecks:= FNumbers.OverflowChecksAt(ANode);
  if LState <> ocUnknown then Exit(LState = ocOn);
  Result:= False;
  { the compiler default comes first in the list, what the project sets comes later and wins }
  for var LSwitch: TPair<string, Boolean> in TProjectProfileCache.ProfileForFile(FUnit.Ctx.Path).Switches do
    if SameText(LSwitch.Key, OVERFLOW_SWITCH) then Result:= LSwitch.Value;
end;

{ True when the operand is computed as an unsigned 32-bit number: only then the subtraction can overflow. }
function TTickScan.IsUnsigned(const ANode: TTSNode): Boolean;
begin
  var LNode: TTSNode:= TBugShapeUnit.Strip(ANode);
  if LNode.IsNull then Exit(False);
  if MatchStr(FUnit.Key(LNode), READING_TEXTS) then Exit(True);
  if (LNode.NodeType = N_CALL) and MatchStr(FUnit.Key(LNode.ChildByField(F_ENTITY)), UNSIGNED_32) then Exit(True);
  Result:= MatchText(FUnit.TypeOf(LNode), UNSIGNED_32);
end;

{ True when the operand is computed as a signed 32-bit number. }
function TTickScan.IsSigned(const ANode: TTSNode): Boolean;
begin
  var LNode: TTSNode:= TBugShapeUnit.Strip(ANode);
  if LNode.IsNull then Exit(False);
  if (LNode.NodeType = N_CALL) and MatchStr(FUnit.Key(LNode.ChildByField(F_ENTITY)), SIGNED_32) then Exit(True);
  Result:= MatchText(FUnit.TypeOf(LNode), SIGNED_32);
end;

{ True when all 64 bits of the expression count: it is compared, or goes into a 64-bit variable. A 32-bit variable or a cast around
  it cuts the surplus off again. }
function TTickScan.KeepsWideResult(const ANode: TTSNode): Boolean;
begin
  var LTop: TTSNode:= ANode;
  while (not LTop.Parent.IsNull) and (LTop.Parent.NodeType = 'exprParens') do LTop:= LTop.Parent;
  var LUp: TTSNode:= LTop.Parent;
  if LUp.IsNull then Exit(False);
  if LUp.NodeType = N_BINARY then Exit(MatchStr(TBugShapeUnit.Op(LUp), ALL_TESTS));
  Result:= (LUp.NodeType = N_ASSIGN) and MatchText(FUnit.TypeOf(Target(LUp)), WIDE_TYPES);
end;

{ Fills FUses: what the variables of the unit get and where they are used. }
procedure TTickScan.ReadUses;
var
  LUse  : TTickUse;
  LValue: Extended;
begin
  var LOther: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;  { variables that also get something else }
  try
    for var LAssign: TTSNode in FUnit.Nodes(N_ASSIGN) do
    begin
      var LName: string:= VarKey(Target(LAssign));
      if LName = '' then Continue;
      var LRight: TTSNode:= LAssign.ChildByField(F_RHS);
      if IsReading(LRight) then
      begin
        LUse:= Default(TTickUse);
        LUse.Reading:= True;
        FUses.AddOrSetValue(LName, LUse);
      end
      else if not (FUnit.ConstValue(LRight, LValue) and (LValue = 0)) then LOther.AddOrSetValue(LName, True);
    end;
    for var LName: string in LOther.Keys do FUses.Remove(LName);
  finally
    LOther.Free;
  end;
  for var LAssign: TTSNode in FUnit.Nodes(N_ASSIGN) do
  begin
    var LName: string:= VarKey(Target(LAssign));
    if (LName = '') or not IsSum(LAssign.ChildByField(F_RHS)) then Continue;
    LUse:= Default(TTickUse);
    LUse.Sum:= True;
    FUses.AddOrSetValue(LName, LUse);
  end;
  for var LBinary: TTSNode in FUnit.Nodes(N_BINARY) do
  begin
    var LOp: string:= TBugShapeUnit.Op(LBinary);
    if (LOp <> OP_SUB) and not MatchStr(LOp, ALL_TESTS) then Continue;
    for var LField: string in [F_LHS, F_RHS] do
    begin
      var LName: string:= VarKey(Bare(LBinary.ChildByField(LField)));
      if (LName = '') or not FUses.TryGetValue(LName, LUse) then Continue;
      if LOp = OP_SUB then LUse.Subtracted:= True
      else LUse.Tested:= True;
      FUses[LName]:= LUse;
    end;
  end;
end;

procedure TTickScan.Report(const ANode: TTSNode; const AMessage: string; const AShown: TTSNode);
begin
  FFound.Add(FUnit.Finding(RULE_TICK_WRAP, ANode, Format(AMessage, [FUnit.Text(AShown)])));
end;

{ Deadline := GetTickCount + 500, and a plain reading kept in a 64-bit variable. }
procedure TTickScan.CheckStore(const AAssign: TTSNode);
var
  LValue: Extended;
begin
  var LTarget: TTSNode:= Target(AAssign);
  var LRight: TTSNode:= AAssign.ChildByField(F_RHS);
  if LTarget.IsNull or FUnit.Key(LTarget).Contains(SEED_NAME) or HandlesRestart(AAssign) then Exit;
  var LUse: TTickUse:= UseOf(LTarget);
  if IsReading(LRight) then
  begin
    { the place is the name alone, without (): the repair replaces it }
    var LName: TTSNode:= if LRight.NodeType = N_CALL then LRight.ChildByField(F_ENTITY) else LRight;
    if MatchText(FUnit.TypeOf(LTarget), WIDE_TYPES) and (LUse.Subtracted or LUse.Tested) then Report(LName, MSG_WIDE, LTarget);
    Exit;
  end;
  if not IsSum(LRight) or LUse.Subtracted then Exit;
  { a variable of this unit that nothing compares is no deadline; a property or a field of another object may be read elsewhere }
  if not LUse.Tested and (FUnit.DeclText(LTarget) <> '') then Exit;
  var LSum: TTSNode:= Bare(LRight);
  for var LField: string in [F_LHS, F_RHS] do
    if FUnit.ConstValue(LSum.ChildByField(LField), LValue) and (LValue > MAX_TICK) then Exit;  { hash arithmetic }
  FReported.AddOrSetValue(VarKey(LTarget), True);
  Report(LRight, MSG_SUM, LTarget);
end;

{ GetTickCount > Deadline, and two variables that hold readings. }
procedure TTickScan.CheckOrder(const ATest: TTSNode);
begin
  if not MatchStr(TBugShapeUnit.Op(ATest), ORDER_TESTS) then Exit;
  var LLeft: TTSNode:= ATest.ChildByField(F_LHS);
  var LRight: TTSNode:= ATest.ChildByField(F_RHS);
  var LReads: Boolean:= IsReading(LLeft) or IsReading(LRight);
  if not LReads and not (IsTick(LLeft) and IsTick(LRight)) then Exit;
  if IsFixed(LLeft) or IsFixed(LRight) then Exit;
  for var LSide: TTSNode in [LLeft, LRight] do
    if FReported.ContainsKey(VarKey(Bare(LSide))) then Exit;
  if not HandlesRestart(ATest) and not BesideDifference(ATest) then Report(ATest, MSG_COMPARE, ATest);
end;

{ GetTickCount - Start where the subtraction raises instead of wrapping, or is computed in 64 bits. }
procedure TTickScan.CheckDifference(const ANode: TTSNode);
begin
  if TBugShapeUnit.Op(ANode) <> OP_SUB then Exit;
  var LLeft: TTSNode:= ANode.ChildByField(F_LHS);
  var LRight: TTSNode:= ANode.ChildByField(F_RHS);
  if not (IsReading(LLeft) or IsTick(LLeft) and IsTick(LRight)) or IsFixed(LRight) then Exit;
  var LMixed: Boolean:= IsUnsigned(LLeft) and IsSigned(LRight) or IsSigned(LLeft) and IsUnsigned(LRight);
  if LMixed and IsTick(LRight) and KeepsWideResult(ANode) and not HandlesRestart(ANode) then
  begin
    Report(ANode, MSG_MIXED, ANode);
    Exit;
  end;
  if IsUnsigned(LLeft) and IsUnsigned(LRight) and ChecksAreOn(ANode) and not HandlesRestart(ANode) then Report(ANode, MSG_CHECKED, ANode);
end;

function TTickScan.Run: TArray<TLintFinding>;
begin
  ReadUses;
  for var LAssign: TTSNode in FUnit.Nodes(N_ASSIGN) do CheckStore(LAssign);
  for var LBinary: TTSNode in FUnit.Nodes(N_BINARY) do
  begin
    CheckOrder(LBinary);
    CheckDifference(LBinary);
  end;
  Result:= FFound.ToArray;
end;

function CheckTickCount(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  if not AUnit.SourceHas(TICK_NAME) then Exit;
  for var LDecl: TTSNode in AUnit.Nodes('declProc') do
    if AUnit.Key(LDecl.ChildByField(F_NAME)) = TICK_NAME then Exit;
  var LScan: TTickScan:= TTickScan.Create(AUnit);
  try
    Result:= LScan.Run;
  finally
    LScan.Free;
  end;
end;

end.
