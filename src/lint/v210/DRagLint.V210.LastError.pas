unit DRagLint.V210.LastError;

{ getlasterror-after-other-call (bug-patterns, warning, CERT ERR30-C): GetLastError, or RaiseLastOSError without an argument, read in
  the failure path of a Win32 call after another call that may replace the code.

  The scan starts at the read and goes backwards over the statements that ran before it on the same straight path:
    * if not A(..) then begin Log(..); E := GetLastError; end -- A, in the condition, is the call the code belongs to;
    * H := A(..); Log(..); if H = 0 then RaiseLastOSError -- A is the last Win32 call assigned to a variable the condition tests;
    * A(..); Log(..); E := GetLastError -- A is the nearest Win32 call.
  Between A and the read there must be a call that may replace the code: a Win32 call whose result is dropped (CloseHandle), an
  RTL call that is known to make Win32 calls (ShowMessage, Writeln), or a routine of the project the index does not prove free of
  effects. Silent when the path holds an earlier GetLastError or SetLastError, when an inner statement (if, loop, try) with calls
  stands between, in the success branch, in an except / finally part, and for every call the rule cannot judge (an unresolved
  method, Free). The Win32 calls are a fixed list of functions that report through GetLastError. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;
const
  /// <summary>Rule id: the last OS error read after another call may have replaced it.</summary>
  RULE_LAST_ERROR = 'getlasterror-after-other-call';

type
  /// <summary>Checker entry points of the rule; called by TV151Dispatch only.</summary>
  /// <remarks>
  /// Stateless; class methods only.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV210LastError = class
  public
    /// <summary>Declares the rule.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Reports every late read of the last OS error.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>The findings; nil when the rule is off or nothing was found.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
  end;
implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  , DRagLint.Analysis.Purity
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the shared node names and helpers of the 2.1 rules
  ;

const
  NAME_GET = 'getlasterror';
  NAME_SET = 'setlasterror';
  NAME_RAISE = 'raiselastoserror';
  N_IF = 'if';
  N_IF_ELSE = 'ifElse';
  N_TRY = 'try';
  N_BLOCK = 'block';
  N_STATEMENTS = 'statements';
  F_THEN = 'then';
  F_OPERATOR = 'operator';
  OP_NOT = 'kNot';
  SIMPLE: array[0..3] of string = (V210_ASSIGN, V210_STATEMENT, 'varDef', 'constInline');
  API_UNITS: array[0..3] of string = ('', 'windows', 'winapi.windows', 'sysutils');
  EFFECT_PROVEN_FREE = 1;
  { Functions that report failure through GetLastError. }
  APIS: array[0..97] of string = (
    'createfile', 'createfilea', 'createfilew', 'readfile', 'writefile', 'closehandle', 'setfilepointer', 'setfilepointerex',
    'setendoffile', 'flushfilebuffers', 'getfilesize', 'getfilesizeex', 'lockfile', 'lockfileex', 'unlockfile', 'unlockfileex',
    'deletefile', 'deletefilew', 'copyfile', 'copyfilew', 'copyfileex', 'movefile', 'movefilew', 'movefileex', 'movefileexw',
    'replacefile', 'createdirectory', 'createdirectoryw', 'removedirectory', 'getfileattributes', 'getfileattributesex',
    'setfileattributes', 'getfiletime', 'setfiletime', 'findfirstfile', 'findnextfile', 'findclose', 'getdiskfreespaceex',
    'deviceiocontrol', 'createprocess', 'createprocessw', 'createprocessasuser', 'createprocesswithlogonw', 'openprocess',
    'terminateprocess', 'getexitcodeprocess', 'createthread', 'createremotethread', 'openprocesstoken', 'openthreadtoken',
    'gettokeninformation', 'adjusttokenprivileges', 'lookupprivilegevalue', 'lookupaccountsid', 'lookupaccountname', 'logonuser',
    'createfilemapping', 'openfilemapping', 'mapviewoffile', 'mapviewoffileex', 'unmapviewoffile', 'virtualalloc', 'virtualfree',
    'virtualprotect', 'readprocessmemory', 'writeprocessmemory', 'createnamedpipe', 'connectnamedpipe', 'disconnectnamedpipe',
    'waitnamedpipe', 'peeknamedpipe', 'setnamedpipehandlestate', 'callnamedpipe', 'transactnamedpipe', 'createpipe',
    'createevent', 'openevent', 'setevent', 'resetevent', 'createmutex', 'openmutex', 'releasemutex', 'createsemaphore',
    'releasesemaphore', 'waitforsingleobject', 'waitformultipleobjects', 'loadlibrary', 'loadlibraryex', 'freelibrary',
    'getprocaddress', 'findresource', 'loadresource', 'openscmanager', 'openservice', 'createservice', 'startservice',
    'controlservice', 'shellexecuteex');
  { RTL / VCL calls that make Win32 calls of their own. }
  NOISY: array[0..10] of string = ('showmessage', 'showmessagefmt', 'messagedlg', 'messagebox', 'writeln', 'outputdebugstring',
    'fileclose', 'fileexists', 'directoryexists', 'sleep', 'forcedirectories');

type
  { What the statements before the read say. }
  TWalk = record
    U: TV210Unit;
    Between: TTSNode;      // the nearest call that may replace the code
    BetweenIsApi: Boolean; // it is a Win32 call whose result is dropped
    Tested: TArray<string>; // variables the condition around the read tests
    Climbed: Boolean;      // an `if` was passed on the way out
    Source: TTSNode;       // the call the code belongs to
    function IsApi(const ACall: TTSNode): Boolean;
    function MayReplace(const ACall: TTSNode): Boolean;
    function Mentions(const ANode: TTSNode; const ANames: array of string): Boolean;
    function ScanStatement(const AStatement: TTSNode): Boolean;
    function ScanBefore(const AList, AStatement: TTSNode): Boolean;
    function ScanIf(const AIf, AFrom: TTSNode): Boolean;
    function Run(const ARead: TTSNode): Boolean;
  end;

{ The qualifier of `Q.Name(..)`, lower case; '' for a bare name. }
function QualifierOf(const AUnit: TV210Unit; const ACall: TTSNode): string;
begin
  var LEntity: TTSNode:= if ACall.NodeType = V210_CALL then ACall.ChildByField(V210_F_ENTITY) else ACall;
  Result:= if LEntity.NodeType = V210_DOT then AUnit.Low(LEntity.ChildByField(V210_F_LHS)) else '';
end;

{ The calls of a node in source order, with a bare statement such as `Log;`. }
function CallsIn(const ANode: TTSNode): TArray<TTSNode>;
begin
  var LCalls: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(ANode, V210_CALL, LCalls);
    if ANode.NodeType = V210_STATEMENT then
    begin
      var LParts: TArray<TTSNode>:= V210Children(ANode);
      if (Length(LParts) = 1) and MatchStr(LParts[0].NodeType, [V210_IDENT, V210_DOT]) then LCalls.Add(LParts[0]);
    end;
    Result:= LCalls.ToArray;
  finally
    LCalls.Free;
  end;
end;

function TWalk.IsApi(const ACall: TTSNode): Boolean;
begin
  if not (MatchStr(U.Low(V210Leaf(ACall)), APIS) and MatchStr(QualifierOf(U, ACall), API_UNITS)) then Exit(False);
  { a routine of the project with a body is not the Win32 function }
  var LSymbol: TSymbol;
  Result:= not (U.Target(V210Leaf(ACall), LSymbol) and (LSymbol.ImplStartLine > 0));
end;

function TWalk.MayReplace(const ACall: TTSNode): Boolean;
begin
  var LSymbol: TSymbol;
  if not U.Target(V210Leaf(ACall), LSymbol) then
    Exit(MatchStr(U.Low(V210Leaf(ACall)), NOISY) and MatchStr(QualifierOf(U, ACall), ['', 'application', 'sysutils', 'dialogs', 'windows']));
  var LFacts: TSymbolFacts:= U.Facts(LSymbol.Id);
  Result:= (LSymbol.ImplStartLine > 0) and (LFacts.EffectFree <> EFFECT_PROVEN_FREE) and
    (TEffectSummary.Decode(LFacts.EffectSummary).Flags * [efGlobal, efUnknown] <> []);
end;

function TWalk.Mentions(const ANode: TTSNode; const ANames: array of string): Boolean;
begin
  Result:= False;
  var LNames: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(ANode, V210_IDENT, LNames);
    for var LName: TTSNode in LNames do
      if MatchStr(U.Low(LName), ANames) then Exit(True);
  finally
    LNames.Free;
  end;
end;

{ Reads one simple statement before the read. False = stop the walk (Source may be set). }
function TWalk.ScanStatement(const AStatement: TTSNode): Boolean;
begin
  Result:= False;
  if Mentions(AStatement, [NAME_GET, NAME_SET, NAME_RAISE]) then Exit;
  var LCalls: TArray<TTSNode>:= CallsIn(AStatement);
  var LLhs: TTSNode:= if AStatement.NodeType = V210_ASSIGN then AStatement.ChildByField(V210_F_LHS) else Default(TTSNode);
  var LIsTested: Boolean:= (not LLhs.IsNull) and (Length(Tested) > 0) and Mentions(LLhs, Tested);
  for var I: Integer:= High(LCalls) downto 0 do
  begin
    if not IsApi(LCalls[I]) then
    begin
      { a call in the arguments of the Win32 call runs before it }
      if Between.IsNull and (not LIsTested) and MayReplace(LCalls[I]) then Between:= LCalls[I];
      Continue;
    end;
    var LDropped: Boolean:= AStatement.NodeType = V210_STATEMENT;
    var LLogged: Boolean:= (not Between.IsNull) and not BetweenIsApi;
    var LStraight: Boolean:= (not Climbed) and (LLogged or not LDropped);
    if LIsTested or LStraight then
    begin
      Source:= LCalls[I];
      Exit;
    end;
    if not LDropped then Exit;
    if Between.IsNull then
    begin
      Between:= LCalls[I];
      BetweenIsApi:= True;
    end;
  end;
  { the tested variable got its value from something else }
  Result:= not LIsTested;
end;

{ Reads the statements of AList that stand before AStatement, nearest first. False = stop. }
function TWalk.ScanBefore(const AList, AStatement: TTSNode): Boolean;
begin
  var LItems: TArray<TTSNode>:= V210Children(AList);
  for var I: Integer:= High(LItems) downto 0 do
  begin
    if LItems[I].StartByte >= AStatement.StartByte then Continue;
    if MatchStr(LItems[I].NodeType, SIMPLE) then
    begin
      if not ScanStatement(LItems[I]) then Exit(False);
    end
    else if Length(CallsIn(LItems[I])) > 0 then Exit(False);
  end;
  Result:= True;
end;

{ Leaves the branch AFrom of AIf. False = stop. }
function TWalk.ScanIf(const AIf, AFrom: TTSNode): Boolean;
begin
  var LCondition: TTSNode:= V210Unwrap(AIf.ChildByField(V210_F_CONDITION));
  Result:= False;
  if V210Same(LCondition, AFrom) or Climbed or Mentions(LCondition, [NAME_GET, NAME_SET]) then Exit;
  var LInThen: Boolean:= V210Same(AIf.ChildByField(F_THEN), AFrom);
  for var LCall: TTSNode in CallsIn(LCondition) do
    if IsApi(LCall) then
    begin
      { `if A(..) then` with the read in the then part, or `if not A(..) .. else`: A did not fail }
      var LNegated: Boolean:= (LCondition.NodeType = V210_UNARY) and not LCondition.ChildByField(F_OPERATOR).IsNull and
        (LCondition.ChildByField(F_OPERATOR).NodeType = OP_NOT);
      var LPlain: Boolean:= V210Same(LCondition, LCall);
      if (LPlain and LInThen) or (LNegated and not LInThen) then Exit;
      Source:= LCall;
      Exit;
    end;
  var LNames: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(LCondition, V210_IDENT, LNames);
    for var LName: TTSNode in LNames do Tested:= Tested + [U.Low(LName)];
  finally
    LNames.Free;
  end;
  Climbed:= True;
  Result:= Length(Tested) > 0;
end;

function TWalk.Run(const ARead: TTSNode): Boolean;
begin
  var LFrom: TTSNode:= ARead;
  var LUp: TTSNode:= ARead.Parent;
  while (not LUp.IsNull) and Source.IsNull do
  begin
    var LGoOn: Boolean;
    if MatchStr(LUp.NodeType, [N_BLOCK, N_STATEMENTS]) then LGoOn:= ScanBefore(LUp, LFrom)
    else if MatchStr(LUp.NodeType, [N_IF, N_IF_ELSE]) then LGoOn:= ScanIf(LUp, LFrom)
    else if LUp.NodeType = N_TRY then LGoOn:= V210Same(LUp.ChildByField(N_TRY), LFrom)
    else LGoOn:= LUp.NodeType.StartsWith('expr') or MatchStr(LUp.NodeType, SIMPLE) or (LUp.NodeType = 'raise');
    if not LGoOn then Break;
    LFrom:= LUp;
    LUp:= LUp.Parent;
  end;
  Result:= not (Source.IsNull or Between.IsNull);
end;

{ True for `GetLastError` and for `RaiseLastOSError` without an argument. }
function IsRead(const AUnit: TV210Unit; const AIdent: TTSNode): Boolean;
begin
  var LName: string:= AUnit.Low(AIdent);
  if LName = NAME_GET then Exit(True);
  Result:= (LName = NAME_RAISE) and not ((AIdent.Parent.NodeType = V210_CALL) and (V210Args(AIdent.Parent) <> nil));
end;

procedure Scan(const AUnit: TV210Unit; const AOut: TList<TLintFinding>);
begin
  var LIdents: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(AUnit.Root, V210_IDENT, LIdents);
    for var LIdent: TTSNode in LIdents do
    begin
      if not IsRead(AUnit, LIdent) then Continue;
      var LWalk: TWalk:= Default(TWalk);
      LWalk.U:= AUnit;
      if not LWalk.Run(LIdent) then Continue;
      AOut.Add(AUnit.Finding(RULE_LAST_ERROR, V210_WARNING, Format('%s here may report the error of %s (line %d), not of %s (line %d): ' +
        'every Win32 call can replace the code. Store GetLastError in a variable directly after %s, before anything else runs',
        [AUnit.Text(LIdent), AUnit.Text(V210Leaf(LWalk.Between)), Integer(LWalk.Between.StartPoint.Row) + 1,
        AUnit.Text(V210Leaf(LWalk.Source)), Integer(LWalk.Source.StartPoint.Row) + 1, AUnit.Text(V210Leaf(LWalk.Source))]), LIdent));
    end;
  finally
    LIdents.Free;
  end;
end;

class procedure TV210LastError.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_LAST_ERROR, V210_BUG, V210_WARNING, 'GetLastError or RaiseLastOSError in the failure path of a Win32 call, ' +
    'after another call that may have replaced the code (CloseHandle, ShowMessage, a logging routine): the wrong error is reported. ' +
    'Store GetLastError directly after the call that failed. Needs --db to judge the project''s own routines'));
end;

class function TV210LastError.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= V210Run(ACtx, RULE_LAST_ERROR, [NAME_GET, NAME_RAISE], Scan);
end;

end.
