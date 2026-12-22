unit DRagLint.V210.HResult;

{ hresult-tested-wrongly (bug-patterns, warning, CWE-253): three wrong tests of an HRESULT.
    * Boolean(Hr), LongBool(Hr), BOOL(Hr): S_OK is 0, so success reads as False and every failure as True;
    * Failed(GetLastError), Succeeded(GetLastError): a Win32 error code is positive, so Failed is always False;
    * CoInitialize(Ex) / OleInitialize, or a variable holding their result, compared with S_OK or 0: they also succeed with
      S_FALSE (already initialised on this thread) and that case is treated as a failure.
  An HRESULT is a local variable or parameter declared so, a call the index resolves to a routine returning HRESULT, or one of a
  few well-known COM functions. Any other comparison with S_OK is not reported: S_FALSE is often a separate answer (IEnumXXX.Next). }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;
const
  /// <summary>Rule id: an HRESULT read as a Boolean, a Win32 error read as an HRESULT, or S_FALSE taken for a failure.</summary>
  RULE_HRESULT = 'hresult-tested-wrongly';

type
  /// <summary>Checker entry points of the rule; called by TV151Dispatch only.</summary>
  /// <remarks>
  /// Stateless; class methods only.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV210HResult = class
  public
    /// <summary>Declares the rule.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Reports every wrong test of an HRESULT.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>The findings; nil when the rule is off or nothing was found.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
  end;
implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the shared node names and helpers of the 2.1 rules
  ;

const
  TYPE_HRESULT = 'hresult';
  BOOL_CASTS: array[0..4] of string = ('boolean', 'longbool', 'bool', 'bytebool', 'wordbool');
  TESTS: array[0..1] of string = ('succeeded', 'failed');
  NAME_GET = 'getlasterror';
  COM_FUNCTIONS: array[0..9] of string = ('cocreateinstance', 'cocreateinstanceex', 'cogetclassobject', 'coinitialize',
    'coinitializeex', 'coinitializesecurity', 'oleinitialize', 'queryinterface', 'shgetfolderpath', 'shgetknownfolderpath');
  INITIALISERS: array[0..2] of string = ('coinitialize', 'coinitializeex', 'oleinitialize');
  OK_VALUES: array[0..2] of string = ('s_ok', 'noerror', '0');
  EQUALITY: array[0..1] of string = ('kEq', 'kNeq');
  F_OPERATOR = 'operator';
  MARK_S_FALSE = 's_false';
  MARK_CHANGED_MODE = 'rpc_e_changed_mode';

function IsHResult(const AUnit: TV210Unit; const ANode: TTSNode): Boolean;
begin
  var LNode: TTSNode:= V210Unwrap(ANode);
  if LNode.IsNull then Exit(False);
  var LName: string:= AUnit.Name(LNode);
  if (LName <> '') and (AUnit.LocalType(LName, LNode) = TYPE_HRESULT) then Exit(True);
  var LSymbol: TSymbol;
  if AUnit.Target(V210Leaf(LNode), LSymbol) then Exit(V210ReturnType(LSymbol.Signature) = TYPE_HRESULT);
  Result:= (LNode.NodeType = V210_CALL) and MatchStr(AUnit.Low(V210Leaf(LNode)), COM_FUNCTIONS);
end;

{ The COM initialiser whose result ANode is: the call itself, or the only one assigned to the variable. }
function InitialiserOf(const AUnit: TV210Unit; const ANode: TTSNode): string;
begin
  Result:= '';
  var LNode: TTSNode:= V210Unwrap(ANode);
  if LNode.IsNull then Exit;
  if LNode.NodeType = V210_CALL then
    Exit(if MatchStr(AUnit.Low(V210Leaf(LNode)), INITIALISERS) then AUnit.Text(V210Leaf(LNode)) else '');
  var LName: string:= AUnit.Name(LNode);
  var LRoutine: TTSNode:= V210Routine(ANode);
  if (LName = '') or LRoutine.IsNull then Exit;
  var LAssigns: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(LRoutine, V210_ASSIGN, LAssigns);
    for var LAssign: TTSNode in LAssigns do
    begin
      var LLhs: TTSNode:= LAssign.ChildByField(V210_F_LHS);
      var LParts: TArray<TTSNode>:= V210Children(LLhs);
      var LTarget: string:= if (AUnit.Name(LLhs) = '') and (LParts <> nil) then AUnit.Name(LParts[0]) else AUnit.Name(LLhs);
      if LTarget <> LName then Continue;
      var LCall: TTSNode:= V210Leaf(LAssign.ChildByField(V210_F_RHS));
      if (Result <> '') or not MatchStr(AUnit.Low(LCall), INITIALISERS) then Exit('');
      Result:= AUnit.Text(LCall);
    end;
  finally
    LAssigns.Free;
  end;
end;

procedure CheckCall(const AUnit: TV210Unit; const ACall: TTSNode; const AOut: TList<TLintFinding>);
begin
  var LArgs: TArray<TTSNode>:= V210Args(ACall);
  var LName: string:= AUnit.Name(ACall.ChildByField(V210_F_ENTITY));
  if (Length(LArgs) <> 1) or (LName = '') then Exit;
  if MatchStr(LName, BOOL_CASTS) and IsHResult(AUnit, LArgs[0]) then
    AOut.Add(AUnit.Finding(RULE_HRESULT, V210_WARNING, Format('%s is False when the call succeeded: S_OK is 0 and every failure code is ' +
      'not 0. Use Succeeded(%s) or Failed(%1:s)', [AUnit.Text(ACall), AUnit.Text(LArgs[0])]), ACall));
  if MatchStr(LName, TESTS) and (AUnit.Low(V210Leaf(LArgs[0])) = NAME_GET) then
    AOut.Add(AUnit.Finding(RULE_HRESULT, V210_WARNING, Format('%s is always %s: GetLastError returns a Win32 error code, not an HRESULT, ' +
      'and those are never negative. Compare the code with ERROR_SUCCESS, or convert it with HResultFromWin32',
      [AUnit.Text(ACall), BoolToStr(LName = TESTS[0], True)]), ACall));
end;

procedure CheckCompare(const AUnit: TV210Unit; const ACompare: TTSNode; const AOut: TList<TLintFinding>);
begin
  var LOperator: TTSNode:= ACompare.ChildByField(F_OPERATOR);
  if LOperator.IsNull or not MatchStr(LOperator.NodeType, EQUALITY) then Exit;
  var LLeft: TTSNode:= ACompare.ChildByField(V210_F_LHS);
  var LRight: TTSNode:= ACompare.ChildByField(V210_F_RHS);
  if MatchStr(AUnit.Low(V210Unwrap(LLeft)), OK_VALUES) then
  begin
    var LSwap: TTSNode:= LLeft;
    LLeft:= LRight;
    LRight:= LSwap;
  end;
  if not MatchStr(AUnit.Low(V210Unwrap(LRight)), OK_VALUES) then Exit;
  var LCall: string:= InitialiserOf(AUnit, LLeft);
  if LCall = '' then Exit;
  { the routine tells S_FALSE or the changed-mode answer apart itself }
  var LRoutine: string:= AUnit.Low(V210Routine(ACompare));
  if ContainsStr(LRoutine, MARK_S_FALSE) or ContainsStr(LRoutine, MARK_CHANGED_MODE) then Exit;
  AOut.Add(AUnit.Finding(RULE_HRESULT, V210_WARNING, Format('%s also succeeds with S_FALSE (COM is already initialised on this thread), ' +
    'and then this test says it failed. Use Succeeded or Failed; a successful call still needs its CoUninitialize', [LCall]), ACompare));
end;

procedure Scan(const AUnit: TV210Unit; const AOut: TList<TLintFinding>);
begin
  var LNodes: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(AUnit.Root, V210_CALL, LNodes);
    for var LCall: TTSNode in LNodes do CheckCall(AUnit, LCall, AOut);
    LNodes.Clear;
    V210Collect(AUnit.Root, V210_BINARY, LNodes);
    for var LCompare: TTSNode in LNodes do CheckCompare(AUnit, LCompare, AOut);
  finally
    LNodes.Free;
  end;
end;

class procedure TV210HResult.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_HRESULT, V210_BUG, V210_WARNING, 'An HRESULT cast to a Boolean (success reads as False), Failed / Succeeded ' +
    'given GetLastError (a Win32 code is never negative), or CoInitialize / CoInitializeEx / OleInitialize compared with S_OK ' +
    '(S_FALSE is a success too). Other comparisons with S_OK are not reported'));
end;

class function TV210HResult.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  { the Boolean casts too: the type of a call may come only through its target, and the file then never says it }
  Result:= V210Run(ACtx, RULE_HRESULT, [TYPE_HRESULT, TESTS[0], TESTS[1], 'initialize', 'cocreateinstance', 'boolean(', 'bool('], Scan);
end;

end.
