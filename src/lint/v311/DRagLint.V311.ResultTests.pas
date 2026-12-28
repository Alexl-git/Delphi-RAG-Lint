unit DRagLint.V311.ResultTests;

{ Four rules about a comparison that asks a function for an answer it never gives:
    handle-tested-wrongly -- CreateFile tested against 0, CreateMutex against INVALID_HANDLE_VALUE;
    count-never-negative -- Count >= 0, Length(S) < 0;
    indexof-skips-first -- List.IndexOf(X) > 0;
    key-state-tested-wrongly -- GetKeyState(VK_SHIFT) <> 0. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  ;

const
  /// <summary>Rule id: the result of a handle function tested against the value of the other kind.</summary>
  RULE_HANDLE_TEST = 'handle-tested-wrongly';
  /// <summary>Rule id: a count compared so that the answer is always the same.</summary>
  RULE_COUNT_TEST = 'count-never-negative';
  /// <summary>Rule id: the first entry of a list counts as not found.</summary>
  RULE_INDEX_TEST = 'indexof-skips-first';
  /// <summary>Rule id: a key state tested for 0 or 1 where only the sign counts.</summary>
  RULE_KEY_STATE = 'key-state-tested-wrongly';

/// <summary>The words of which a file must hold one before handle-tested-wrongly reads it.</summary>
/// <returns>Lower-case names of the handle functions.</returns>
function HandleWords: TArray<string>;
/// <summary>Reports handle functions tested against the wrong failure value, directly or through the variable that got the handle.</summary>
/// <param name="AUnit">The unit being linted.</param>
/// <param name="AOut">Receives the findings.</param>
/// <remarks>Silent when the code between the call and the test, or the same condition, names the right value too.</remarks>
procedure ScanHandleTests(const AUnit: TV210Unit; const AOut: TList<TLintFinding>);
/// <summary>Reports Count and Length compared with a bound below their smallest value.</summary>
/// <param name="AUnit">The unit being linted.</param>
/// <param name="AOut">Receives the findings.</param>
/// <remarks>Count only of a list class of the RTL; another class may use -1 for unknown.</remarks>
procedure ScanCountTests(const AUnit: TV210Unit; const AOut: TList<TLintFinding>);
/// <summary>Reports IndexOf, IndexOfName and IndexOfObject of a list compared with > 0, >= 1, <= 0 or < 1.</summary>
/// <param name="AUnit">The unit being linted.</param>
/// <param name="AOut">Receives the findings.</param>
/// <remarks>The type of the list must be known. IndexOf of a string is not looked at: there > 0 may mean "not at the start".</remarks>
procedure ScanIndexTests(const AUnit: TV210Unit; const AOut: TList<TLintFinding>);
/// <summary>Reports GetKeyState and GetAsyncKeyState compared with 0 or 1 for a key that does not toggle.</summary>
/// <param name="AUnit">The unit being linted.</param>
/// <param name="AOut">Receives the findings.</param>
procedure ScanKeyStates(const AUnit: TV210Unit; const AOut: TList<TLintFinding>);

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V210.NumFacts
  , DRagLint.V311.CallFacts
  ;

const
  F_OPERATOR = 'operator';
  K_EQ = 'kEq';
  K_NEQ = 'kNeq';
  K_LT = 'kLt';
  K_GT = 'kGt';
  K_LTE = 'kLte';
  K_GTE = 'kGte';
  ZERO = '0';
  ONE = '1';
  MINUS_ONE = '-1';
  INVALID = 'invalid_handle_value';
  { these return INVALID_HANDLE_VALUE when they fail }
  FAIL_INVALID: array[0..18] of string = ('createfile', 'createfilea', 'createfilew', 'fileopen', 'filecreate', 'findfirstfile', 'findfirstfilea',
    'findfirstfilew', 'findfirstfileex', 'findfirstfileexw', 'createnamedpipe', 'createnamedpipea', 'createnamedpipew', 'createmailslot',
    'createtoolhelp32snapshot', 'findfirstchangenotification', 'findfirstchangenotificationa', 'findfirstchangenotificationw', 'findfirstvolume');
  { these return 0 }
  FAIL_ZERO: array[0..25] of string = ('createmutex', 'createmutexa', 'createmutexw', 'createevent', 'createeventa', 'createeventw', 'createsemaphore',
    'createsemaphorea', 'createsemaphorew', 'openprocess', 'openthread', 'createfilemapping', 'createfilemappinga', 'createfilemappingw',
    'openfilemapping', 'openfilemappinga', 'openfilemappingw', 'openmutex', 'openevent', 'createthread', 'loadlibrary', 'loadlibraryex', 'openscmanager',
    'openservice', 'getmodulehandle', 'createjobobject');
  UNSIGNED: array[0..5] of string = ('thandle', 'cardinal', 'dword', 'longword', 'nativeuint', 'hfile');
  MSG_NOT_ZERO = '%s returns INVALID_HANDLE_VALUE (-1) when it fails, never 0: this test takes a failed call for a good handle. Compare with INVALID_HANDLE_VALUE';
  MSG_NOT_INVALID = '%s returns 0 when it fails, never INVALID_HANDLE_VALUE: this test never sees the failure. Compare with 0';

  LISTS: array[0..13] of string = ('tstrings', 'tstringlist', 'tlist', 'tobjectlist', 'tcomponentlist', 'tclasslist', 'tthreadlist', 'tinterfacelist',
    'tcollection', 'townedcollection', 'tbits', 'thashedstringlist', 'tqueue', 'tstack');
  GENERIC_LISTS: array[0..7] of string = ('tlist<', 'tobjectlist<', 'tdictionary<', 'tobjectdictionary<', 'tqueue<', 'tstack<', 'ilist<', 'idictionary<');
  UNIT_PREFIXES: array[0..3] of string = ('system.classes.', 'classes.', 'system.generics.collections.', 'generics.collections.');
  P_COUNT = 'count';
  F_LENGTH = 'length';
  MSG_COUNT = '%s is never below 0, so this comparison is always %s. Did you mean %s?';

  INDEX_NAMES: array[0..2] of string = ('indexof', 'indexofname', 'indexofobject');
  MSG_INDEX = '%s returns 0 for the first entry and -1 for none: this test treats the first entry as not found. Compare with >= 0 or < 0';

  KEY_NAMES: array[0..1] of string = ('getkeystate', 'getasynckeystate');
  TOGGLES: array[0..3] of string = ('vk_capital', 'vk_numlock', 'vk_scroll', 'vk_insert');
  MSG_KEY_STATE = 'GetKeyState also returns a value other than 0 for a key that is up: the lowest bit changes with every press. The key is down when the ' +
    'result is negative: GetKeyState(%s) < 0';
  MSG_KEY_ASYNC = 'GetAsyncKeyState also returns 1 for a key that was pressed earlier and is up now. The key is down when the result is negative: ' +
    'GetAsyncKeyState(%s) < 0';

type
  { A comparison with the constant side turned to the right. }
  TTest = record
    Left: TTSNode;
    Right: string;
    Operation: string;
  end;

  TTestCheck = reference to procedure(const ATest: TTest; const ANode: TTSNode);

function Turned(const AOperation: string): string;
begin
  if AOperation = K_LT then Exit(K_GT);
  if AOperation = K_GT then Exit(K_LT);
  if AOperation = K_LTE then Exit(K_GTE);
  if AOperation = K_GTE then Exit(K_LTE);
  Result:= AOperation;
end;

{ Calls ACheck for every comparison of the unit with 0, 1, -1 or INVALID_HANDLE_VALUE. }
procedure ForEachTest(const AUnit: TV210Unit; const ACheck: TTestCheck);

  { the constant a node is, without blanks and casts; '' for everything else }
  function ConstantOf(const ANode: TTSNode): string;
  begin
    Result:= AUnit.Low(WithoutCast(AUnit, ANode)).Replace(' ', '');
    if not MatchStr(Result, [ZERO, ONE, MINUS_ONE, INVALID]) then Result:= '';
  end;

var
  LTest: TTest;
begin
  for var LNode: TTSNode in NodesOf(AUnit.Root, V210_BINARY) do
  begin
    var LOperator: TTSNode:= LNode.ChildByField(F_OPERATOR);
    if LOperator.IsNull or not MatchStr(LOperator.NodeType, [K_EQ, K_NEQ, K_LT, K_GT, K_LTE, K_GTE]) then Continue;
    LTest.Operation:= LOperator.NodeType;
    LTest.Left:= WithoutCast(AUnit, LNode.ChildByField(V210_F_LHS));
    LTest.Right:= ConstantOf(LNode.ChildByField(V210_F_RHS));
    if LTest.Right = '' then
    begin
      LTest.Left:= WithoutCast(AUnit, LNode.ChildByField(V210_F_RHS));
      LTest.Right:= ConstantOf(LNode.ChildByField(V210_F_LHS));
      LTest.Operation:= Turned(LTest.Operation);
    end;
    if (LTest.Right <> '') and not LTest.Left.IsNull then ACheck(LTest, LNode);
  end;
end;

{ ---- handle-tested-wrongly ---- }

function HandleWords: TArray<string>;
begin
  Result:= ['createfile', 'fileopen', 'filecreate', 'findfirst', 'createnamedpipe', 'createmailslot', 'createtoolhelp32snapshot', INVALID];
end;

{ The text from AFrom to the end of the whole condition that holds ANode, lower case. }
function TextUpToCondition(const AUnit: TV210Unit; const ANode: TTSNode; AFrom: Cardinal): string;
begin
  var LTop: TTSNode:= ANode;
  while (not LTop.Parent.IsNull) and MatchStr(LTop.Parent.NodeType, [V210_BINARY, V210_UNARY, 'exprParens']) do LTop:= LTop.Parent;
  var LRoutine: TTSNode:= V210Routine(ANode);
  if (AFrom = 0) or LRoutine.IsNull then Exit(AUnit.Low(LTop));
  { byte offsets inside the routine: the text of the routine is ASCII up to a comment, so a character too many does no harm }
  var LText: string:= AUnit.Low(LRoutine);
  Result:= Copy(LText, Integer(AFrom - LRoutine.StartByte) + 1, Integer(LTop.EndByte - AFrom) + 1);
end;

procedure ScanHandleTests(const AUnit: TV210Unit; const AOut: TList<TLintFinding>);
begin
  ForEachTest(AUnit,
    procedure(const ATest: TTest; const ANode: TTSNode)
    begin
      var LFrom: Cardinal:= 0;
      var LCall: TTSNode:= ATest.Left;
      var LIsVariable: Boolean:= LCall.NodeType <> V210_CALL;
      if LIsVariable then LCall:= LastValue(AUnit, ATest.Left, LFrom);
      if LCall.IsNull or (LCall.NodeType <> V210_CALL) then Exit;
      var LName: string:= SystemCallName(AUnit, LCall);
      var LMessage: string:= '';
      if (ATest.Right = ZERO) and MatchStr(LName, FAIL_INVALID) then
      begin
        { an Integer that holds -1 is below 0: only = and <> are wrong for it. >= 0 and < 0 of an unsigned type are told by the compiler }
        var LIsOrder: Boolean:= MatchStr(ATest.Operation, [K_GT, K_LTE]);
        var LType: string:= if LIsVariable then DeclaredType(AUnit, AUnit.Low(ATest.Left), ATest.Left) else UNSIGNED[0];
        if MatchStr(ATest.Operation, [K_EQ, K_NEQ]) or (LIsOrder and MatchStr(LType, UNSIGNED)) then LMessage:= MSG_NOT_ZERO;
        var LText: string:= TextUpToCondition(AUnit, ANode, LFrom);
        if ContainsStr(LText, INVALID) or ContainsStr(LText.Replace(' ', ''), '=' + MINUS_ONE) or ContainsStr(LText.Replace(' ', ''), '>' + MINUS_ONE) then Exit;
      end
      else if (ATest.Right = INVALID) and MatchStr(ATest.Operation, [K_EQ, K_NEQ]) and MatchStr(LName, FAIL_ZERO) then
      begin
        LMessage:= MSG_NOT_INVALID;
        var LText: string:= TextUpToCondition(AUnit, ANode, LFrom).Replace(' ', '');
        var LTested: string:= AUnit.Low(ATest.Left).Replace(' ', '');
        if ContainsStr(LText, LTested + '=0') or ContainsStr(LText, LTested + '<>0') or ContainsStr(LText, LTested + '>0') then Exit;
      end;
      if LMessage <> '' then AOut.Add(AUnit.Finding(RULE_HANDLE_TEST, V210_WARNING, Format(LMessage, [AUnit.Text(V210Leaf(LCall))]), ANode));
    end);
end;

{ ---- the types of a receiver ---- }

{ The class of a list, lower case and without its unit; '' when the type is unknown or no list. }
function ListTypeOf(const AFacts: TNumUnit; const ANode: TTSNode): string;
begin
  Result:= AFacts.TypeOf(V210Unwrap(ANode)).ToLower.Replace(' ', '');
  for var LPrefix: string in UNIT_PREFIXES do
    if Result.StartsWith(LPrefix) then Result:= Result.Substring(Length(LPrefix));
  var LIsList: Boolean:= MatchStr(Result, LISTS);
  for var LStart: string in GENERIC_LISTS do LIsList:= LIsList or Result.StartsWith(LStart);
  if not LIsList then Result:= '';
end;

{ Runs ACheck with the number facts of the unit, which know the types of names and fields. }
procedure WithFacts(const AUnit: TV210Unit; const ACheck: TProc<TNumUnit>);
begin
  var LParsed: TParsedFile:= TAstParseCache.Get(AUnit.Ctx.Path);
  var LFacts: TNumUnit:= TNumUnit.Create(AUnit.Ctx.Path, LParsed.Src, AUnit.Root, AUnit.Ctx.Store);
  try
    ACheck(LFacts);
  finally
    LFacts.Free;
  end;
end;

{ ---- count-never-negative ---- }

procedure ScanCountTests(const AUnit: TV210Unit; const AOut: TList<TLintFinding>);
begin
  WithFacts(AUnit,
    procedure(AFacts: TNumUnit)
    begin
      ForEachTest(AUnit,
        procedure(const ATest: TTest; const ANode: TTSNode)
        begin
          var LAnswer: string:= '';
          var LInstead: string:= '';
          if ((ATest.Right = ZERO) and (ATest.Operation = K_GTE)) or ((ATest.Right = MINUS_ONE) and MatchStr(ATest.Operation, [K_GT, K_NEQ])) then
          begin
            LAnswer:= 'True';
            LInstead:= '> 0';
          end
          else if ((ATest.Right = ZERO) and (ATest.Operation = K_LT)) or ((ATest.Right = MINUS_ONE) and MatchStr(ATest.Operation, [K_EQ, K_LTE])) then
          begin
            LAnswer:= 'False';
            LInstead:= '= 0';
          end;
          if LAnswer = '' then Exit;
          var LIsCount: Boolean:= False;
          if ATest.Left.NodeType = V210_DOT then
            LIsCount:= (AUnit.Low(ATest.Left.ChildByField(V210_F_RHS)) = P_COUNT) and (ListTypeOf(AFacts, ATest.Left.ChildByField(V210_F_LHS)) <> '')
          else if ATest.Left.NodeType = V210_CALL then
            LIsCount:= AFacts.RtlName(ATest.Left.ChildByField(V210_F_ENTITY)) = F_LENGTH;
          if LIsCount then
            AOut.Add(AUnit.Finding(RULE_COUNT_TEST, V210_WARNING, Format(MSG_COUNT, [AUnit.Text(ATest.Left), LAnswer, LInstead]), ANode));
        end);
    end);
end;

{ ---- indexof-skips-first ---- }

procedure ScanIndexTests(const AUnit: TV210Unit; const AOut: TList<TLintFinding>);
begin
  WithFacts(AUnit,
    procedure(AFacts: TNumUnit)
    begin
      ForEachTest(AUnit,
        procedure(const ATest: TTest; const ANode: TTSNode)
        begin
          var LIsSkip: Boolean:= ((ATest.Right = ZERO) and MatchStr(ATest.Operation, [K_GT, K_LTE])) or
            ((ATest.Right = ONE) and MatchStr(ATest.Operation, [K_GTE, K_LT]));
          if not LIsSkip or (ATest.Left.NodeType <> V210_CALL) then Exit;
          var LEntity: TTSNode:= ATest.Left.ChildByField(V210_F_ENTITY);
          if LEntity.IsNull or (LEntity.NodeType <> V210_DOT) or not MatchStr(AUnit.Low(LEntity.ChildByField(V210_F_RHS)), INDEX_NAMES) then Exit;
          if ListTypeOf(AFacts, LEntity.ChildByField(V210_F_LHS)) <> '' then
            AOut.Add(AUnit.Finding(RULE_INDEX_TEST, V210_WARNING, Format(MSG_INDEX, [AUnit.Text(LEntity)]), ANode));
        end);
    end);
end;

{ ---- key-state-tested-wrongly ---- }

procedure ScanKeyStates(const AUnit: TV210Unit; const AOut: TList<TLintFinding>);
begin
  ForEachTest(AUnit,
    procedure(const ATest: TTest; const ANode: TTSNode)
    begin
      if (ATest.Left.NodeType <> V210_CALL) or not MatchStr(ATest.Right, [ZERO, ONE]) or MatchStr(ATest.Operation, [K_LT, K_GTE]) then Exit;
      var LName: string:= SystemCallName(AUnit, ATest.Left);
      var LArgs: TArray<TTSNode>:= V210Args(ATest.Left);
      if not MatchStr(LName, KEY_NAMES) or (Length(LArgs) <> 1) then Exit;
      { the toggle bit of Caps Lock and its like is what the code wants }
      if (LName = KEY_NAMES[0]) and MatchStr(AUnit.Low(V210Unwrap(LArgs[0])), TOGGLES) then Exit;
      AOut.Add(AUnit.Finding(RULE_KEY_STATE, V210_WARNING, Format(if LName = KEY_NAMES[0] then MSG_KEY_STATE else MSG_KEY_ASYNC, [AUnit.Text(LArgs[0])]), ANode));
    end);
end;

end.
