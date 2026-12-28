unit DRagLint.Diagnostics.ControlFlowChecks;

{ Clippy-parity wave (plan 2026-10-27-clippy-rules-plan.md), lane L5.
  Pure-AST checks over loops, early exits and self-recursion. No symbol store is
  needed; the store parameter of Check is accepted for the shared checker shape.
  Rules: loop-condition-invariant, for-bound-modified-in-body, infinite-loop-no-exit,
  redundant-continue-exit, else-after-exit, unconditional-recursion.
  Every rule is conservative: it fires only on shapes where the verdict does not
  depend on facts the AST cannot see (field values, var parameters, callee bodies).
  Fixtures: tests\lint\<id>.pas. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  , DRagLint.Lint.Config
  ;

type
  /// <summary>Checker for the loop-condition-invariant, for-bound-modified-in-body, infinite-loop-no-exit, redundant-continue-exit, else-after-exit, unconditional-recursion rules.</summary>
  /// <remarks>
  /// Stateless; thread-safe. Called from DoLint and DoLintAll behind
  /// LintRuleWants(rule, LINT_GATE_CONTROL_FLOW). All six rules are emitted on every
  /// call; the CLI filters by --rule and by the enabled set (else-after-exit is OFF by default).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
  /// <para>Used in units: DRagLint.CLI.LintRun</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TControlFlowChecker = class
  public
    /// <summary>Runs the ControlFlowChecks rules against one source file.</summary>
    /// <param name="AFile">Absolute path to the .pas/.inc source file.</param>
    /// <param name="ACfg">Effective lint configuration (thresholds via ThresholdFor).</param>
    /// <param name="AStore">Optional symbol store; nil when the run has no index. Unused: the rules are store-free.</param>
    /// <param name="AFileId">File id within AStore (ignored when AStore is nil).</param>
    /// <returns>One finding per violation; empty when clean or unparsable. The CLI filters by --rule.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLint (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
    /// <para>Calls: DRagLint.Diagnostics.ControlFlowChecks.TCfRun.Create, DRagLint.Diagnostics.ControlFlowChecks.TCfRun.Run, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, TreeSitter.TTSTree.RootNode</para>
    /// <para>Returns: nil; Run.Run(PF.Tree.RootNode)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Diagnostics.ControlFlowChecks.TCfRun.Create"/>
    /// <seealso cref="DRagLint.Diagnostics.ControlFlowChecks.TCfRun.Run"/>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
    /// <seealso cref="TreeSitter.TTSTree.RootNode"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Check(const AFile: string; const ACfg: TLintConfig;
      const AStore: ISymbolStore; AFileId: Int64): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.SysUtils
  , System.Math
  , System.StrUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Analysis.Flow.Lattices
  ;

const
  QUALIFIED_EXIT  = 'system.exit';
  QUALIFIED_BREAK = 'system.break';

  { RTL routines whose arguments are read, never written: passing a local to one of
    these does not count as a possible modification (loop-condition-invariant). }
  PURE_ARG_ROUTINES: array[0..16] of string = (
    'writeln', 'write', 'inttostr', 'format', 'length', 'ord', 'chr', 'abs', 'sqr',
    'odd', 'min', 'max', 'copy', 'pos', 'uppercase', 'lowercase', 'trim'
  );

  { RTL routines that only READ their arguments and have no side effect; a loop condition may call
    them and still count as invariant when its variables are (loop-condition-invariant). }
  COND_PURE_ROUTINES: array[0..14] of string = (
    'length', 'ord', 'chr', 'abs', 'sqr', 'odd', 'min', 'max', 'assigned', 'high', 'low', 'pos', 'trim',
    'lowercase', 'uppercase'
  );

type
  { One walk over one parsed file. Private to this unit. }
  TCfRun = class  // dl:ok high-response@99a7 -- REVIEWED 2026-11-21 SLZ-S04: RFC 89; design-level finding, not a local equivalent edit; restructuring deferred (risk to the checker behaviour outweighs the gain)
  strict private
    FSrc      : TBytes;
    FFile     : string;
    FFindings : TList<TLintFinding>;
    FLocals   : TDictionary<string, Boolean>;
    FNested   : Boolean;
    FForChecked: TTSNode; { the for statement CheckFor looks at }
    FLeavingIsFine: Boolean; { CheckFor: a change directly before Break / Exit is no change of the running loop }
    FProcCount: TDictionary<string, Integer>;
    FOverloads: TDictionary<string, Boolean>;  { last name part of every routine declared with overload }
    FSelfMin  : Integer;                       { arguments the routine under unconditional-recursion needs .. }
    FSelfMax  : Integer;                       { .. and takes }
    function Txt(const N: TTSNode): string;
    class function IsTrivia(const N: TTSNode): Boolean; static;
    class function IsLoop(const N: TTSNode): Boolean; static;
    procedure EmitAt(const ANode: TTSNode; const ARuleId, AMessage, ASeverity: string);
    procedure Stmts(const N: TTSNode; AList: TList<TTSNode>);
    function LastStmt(const N: TTSNode): TTSNode;
    function BareWord(const S: TTSNode; const AWord: string): Boolean;
    function CallNameOf(const S: TTSNode): string;
    function HasNested(const N: TTSNode): Boolean;
    function HasExit(const N: TTSNode; AInner: Integer): Boolean;
    function RootIdent(const N: TTSNode): string;
    function ThroughPointer(const N: TTSNode): Boolean;
    function MentionsAny(const N: TTSNode; ANames: TDictionary<string, Boolean>): Boolean;
    function BodyModifies(const N: TTSNode; ANames: TDictionary<string, Boolean>; AStrictCalls: Boolean): Boolean;
    function LeavesNext(const N: TTSNode): Boolean;
    function BodyIncDec(const N: TTSNode; ANames: TDictionary<string, Boolean>): Boolean;
    function IsPureCondCall(const N: TTSNode): Boolean;
    function CollectCondIdents(const N: TTSNode; ANames: TDictionary<string, Boolean>): Boolean;
    procedure CheckInvariantCond(const N, ACond, ABody: TTSNode; AIsRepeat: Boolean);
    procedure CollectLocals(const N: TTSNode);
    procedure CountProcs(const N: TTSNode);
    function ProcKey(const AHeader: TTSNode; out AMethod: string): string;
    function IsExitStmt(const S: TTSNode): Boolean;
    function ExprCallsSelf(const N: TTSNode; const AName: string; AIsFunc: Boolean): TTSNode;
    class function EndsByException(const N: TTSNode): Boolean; static;
    procedure CheckWhile(const N: TTSNode);
    procedure CheckRepeat(const N: TTSNode);
    procedure CheckFor(const N: TTSNode);
    procedure CheckLoopTail(const N: TTSNode);
    function IsOnly(const ABranch: TTSNode; const AWord: string): Boolean;
    procedure CheckTail(const ABody: TTSNode; const AWord, AMessage: string; AEndLine: Integer);
    function BranchLeaves(const ABranch: TTSNode): Boolean;
    function ChainArmsLeave(const N: TTSNode): Boolean;
    procedure CheckIfElse(const N: TTSNode);
    function ListCallsSelf(const N: TTSNode; const AName: string; AIsFunc: Boolean): TTSNode;
    function StatementCallsSelf(const S: TTSNode; const AName: string; AIsFunc: Boolean; out AStop: Boolean): TTSNode;
    function TakesArguments(ACount: Integer): Boolean;
    procedure CountParameters(const AHeader: TTSNode);
    function HandsOnNames(const AHit, AHeader: TTSNode): Boolean;
    function HasInnerNamed(const ANode: TTSNode; const AName: string): Boolean;
    procedure CheckProc(const N: TTSNode);
    procedure Visit(const N: TTSNode);
  public
    constructor Create(const AFile: string; const ASrc: TBytes);
    destructor Destroy; override;
    function Run(const ARoot: TTSNode): TArray<TLintFinding>;
  end;

constructor TCfRun.Create(const AFile: string; const ASrc: TBytes);
begin
  inherited Create;
  FFile:= AFile;
  FSrc := ASrc;
  FFindings := TList<TLintFinding>.Create;
  FLocals   := TDictionary<string, Boolean>.Create;
  FProcCount:= TDictionary<string, Integer>.Create;
  FOverloads:= TDictionary<string, Boolean>.Create;
end;

destructor TCfRun.Destroy;
begin
  FOverloads.Free;
  FProcCount.Free;
  FLocals.Free;
  FFindings.Free;
  inherited Destroy;
end;

function TCfRun.Txt(const N: TTSNode): string;
var
  S, E: Integer;
begin
  Result:= '';
  if N.IsNull then Exit;
  S:= Integer(N.StartByte);
  E:= Integer(N.EndByte);
  if (E <= S) or (S < 0) or (E > Length(FSrc)) then Exit;
  Result:= TEncoding.UTF8.GetString(FSrc, S, E - S);
end;

class function TCfRun.IsTrivia(const N: TTSNode): Boolean;
var
  T: string;
begin
  T:= N.NodeType;
  Result:= (T = 'comment') or (T = 'pp')
    or ((Length(T) > 1) and (T[1] = 'k') and CharInSet(T[2], ['A'..'Z']));
end;

class function TCfRun.IsLoop(const N: TTSNode): Boolean;
var
  T: string;
begin
  T:= N.NodeType;
  Result:= (T = 'while') or (T = 'repeat') or (T = 'for') or (T = 'foreach');
end;

procedure TCfRun.EmitAt(const ANode: TTSNode; const ARuleId, AMessage, ASeverity: string);
var
  P: TTSPoint;
  F: TLintFinding;
begin
  P:= ANode.StartPoint;
  F:= Default(TLintFinding);
  F.RuleId   := ARuleId;
  F.Severity := ASeverity;
  F.Message  := AMessage;
  F.FilePath := FFile;
  F.StartLine:= Integer(P.Row) + 1;
  F.StartCol := TAstParseCache.CharCol(F.FilePath, P); { 1.52 BK-COLS2: character column }
  F.EndLine  := F.StartLine;
  F.EndCol   := F.StartCol + Length(Trim(Txt(ANode)));
  FFindings.Add(F);
end;

{ The statements of a block / statements node, or the node itself when it is a lone statement. }
procedure TCfRun.Stmts(const N: TTSNode; AList: TList<TTSNode>);
var
  I: Integer;
begin
  if N.IsNull then Exit;
  if (N.NodeType = 'block') or (N.NodeType = 'statements') then
  begin
    for I:= 0 to N.NamedChildCount - 1 do
      if not IsTrivia(N.NamedChild(I)) then AList.Add(N.NamedChild(I));
  end
  else
    AList.Add(N);
end;

function TCfRun.LastStmt(const N: TTSNode): TTSNode;
var
  L: TList<TTSNode>;
begin
  L:= TList<TTSNode>.Create;
  try
    Stmts(N, L);
    Result:= if L.Count > 0 then L.Last else Default(TTSNode);
  finally
    L.Free;
  end;
end;

{ A statement that is exactly the bare identifier AWord (Exit, Break, Continue, ...). }
function TCfRun.BareWord(const S: TTSNode; const AWord: string): Boolean;
begin
  Result:= (not S.IsNull) and (S.NodeType = 'statement') and (S.NamedChildCount = 1)
    and (S.NamedChild(0).NodeType = 'identifier') and SameText(Trim(Txt(S.NamedChild(0))), AWord);
end;

{ Lower-cased callee of a statement-level call `Name(...)`, or '' for any other statement. }
function TCfRun.CallNameOf(const S: TTSNode): string;
var
  C, Ent: TTSNode;
begin
  Result:= '';
  if S.IsNull or (S.NodeType <> 'statement') or (S.NamedChildCount <> 1) then Exit;
  C:= S.NamedChild(0);
  if C.NodeType <> 'exprCall' then Exit;
  Ent:= C.ChildByField('entity');
  if (not Ent.IsNull) and (Ent.NodeType = 'identifier') then Result:= LowerCase(Trim(Txt(Ent)));
end;

{ True when a descendant of N (not N itself) is a nested routine or an anonymous method. }
function TCfRun.HasNested(const N: TTSNode): Boolean;
var
  I: Integer;
  C: TTSNode;
begin
  Result:= False;
  for I:= 0 to N.NamedChildCount - 1 do
  begin
    C:= N.NamedChild(I);
    if (C.NodeType = 'defProc') or (C.NodeType = 'lambda') or HasNested(C) then Exit(True);
  end;
end;

{ True when the code under N can leave the enclosing loop: a Break that belongs to
  it (AInner = 0), Exit, raise, goto, asm, Halt / Abort / RunError. Nested routines
  and anonymous methods are not entered; a Break inside an inner loop only leaves that loop. }
function TCfRun.HasExit(const N: TTSNode; AInner: Integer): Boolean;  // dl:ok too-many-exit-points@3ef6 -- REVIEWED 2026-12-27 INT29: now too-many-exit-points 8, more branches of the same kind, the reason stands; REVIEWED 2026-10-27: early-out guards of a recursive tree search; a single exit would nest every guard
var
  I    : Integer;
  T, Cn: string;
  Inner: Integer;
begin
  Result:= False;
  if N.IsNull then Exit;
  T:= N.NodeType;
  if (T = 'defProc') or (T = 'lambda') then Exit;
  if (T = 'raise') or (T = 'goto') or (T = 'asm') then Exit(True);
  if T = 'statement' then
  begin
    if BareWord(N, 'Exit') then Exit(True);
    if BareWord(N, 'Break') and (AInner = 0) then Exit(True);
    Cn:= CallNameOf(N);
    if (Cn = 'exit') or (Cn = 'halt') or (Cn = 'abort') or (Cn = 'runerror') or (Cn = 'exitprocess') then
      Exit(True);
    { 2.8: the qualified form, needed where the class has an Exit method of its own }
    Cn:= LowerCase(Copy(TrimLeft(Txt(N)), 1, Length(QUALIFIED_BREAK)));
    if (Copy(Cn, 1, Length(QUALIFIED_EXIT)) = QUALIFIED_EXIT) or ((Cn = QUALIFIED_BREAK) and (AInner = 0)) then Exit(True);
  end;
  Inner:= AInner;
  if IsLoop(N) then Inc(Inner);
  for I:= 0 to N.NamedChildCount - 1 do
    if HasExit(N.NamedChild(I), Inner) then Exit(True);
end;

{ Leftmost identifier of an assignment target (`A`, `A.B`, `A[I]`), lower-cased; '' otherwise. }
function TCfRun.RootIdent(const N: TTSNode): string;
var
  C: TTSNode;
begin
  Result:= '';
  C:= N;
  while not C.IsNull do
  begin
    if C.NodeType = 'identifier' then Exit(LowerCase(Trim(Txt(C))));
    if C.NodeType = 'exprDot' then C:= C.ChildByField('lhs')
    else if (C.NodeType = 'exprSubscript') or (C.NodeType = 'exprCall') then C:= C.ChildByField('entity')
    else if (C.NodeType = 'exprParens') and (C.NamedChildCount = 1) then C:= C.NamedChild(0)
    else Exit;
  end;
end;

{ 2.8: P^, P^.F, P^[I]: the storage lies behind a pointer, so it is no part of the variable P. }
function TCfRun.ThroughPointer(const N: TTSNode): Boolean;
begin
  Result:= False;
  var C: TTSNode:= N;
  while (not C.IsNull) and not Result do
  begin
    Result:= Txt(C).TrimRight.EndsWith('^');
    if C.NodeType = 'exprDot' then C:= C.ChildByField('lhs')
    else if (C.NodeType = 'exprSubscript') or (C.NodeType = 'exprCall') then C:= C.ChildByField('entity')
    else if (C.NodeType = 'exprParens') and (C.NamedChildCount = 1) then C:= C.NamedChild(0)
    else Break;
  end;
end;

function TCfRun.MentionsAny(const N: TTSNode; ANames: TDictionary<string, Boolean>): Boolean;
var
  I: Integer;
begin
  Result:= False;
  if N.IsNull then Exit;
  if N.NodeType = 'exprArgNamed' then Exit(MentionsAny(ArgValueNode(N), ANames));  // the label is not a read
  if (N.NodeType = 'identifier') and ANames.ContainsKey(LowerCase(Trim(Txt(N)))) then Exit(True);
  for I:= 0 to N.NamedChildCount - 1 do
    if MentionsAny(N.NamedChild(I), ANames) then Exit(True);
end;

{ True when the code under N may change one of ANames: assignment, for-loop variable,
  foreach variable, address-of, asm, or (AStrictCalls) handing the name to a call
  whose callee is not a known read-only RTL routine (a possible var / out argument). }
function TCfRun.BodyModifies(const N: TTSNode; ANames: TDictionary<string, Boolean>; AStrictCalls: Boolean): Boolean;  // dl:ok too-many-exit-points@0759 -- REVIEWED 2026-10-27: early-out guards of a recursive tree search; a single exit would nest every guard
var
  I      : Integer;
  T, Cn  : string;
  Ent    : TTSNode;
  Safe   : Boolean;
  Pure   : string;
  Root   : string;
begin
  Result:= False;
  if N.IsNull then Exit;
  T:= N.NodeType;
  { A with is NOT a modification by itself (RF 2026-11-08, uStyles.pas:506): the names tracked here are
    plain locals, which a with-target cannot reach without the body naming them; the walk below sees
    an assignment / Inc / var-argument inside the with body like any other. asm stays opaque. }
  { 2.12, for-bound-modified-in-body: neither asm nor @X shows a change }
  if T = 'asm' then Exit(not FLeavingIsFine);
  if T = 'assignment' then
  begin
    if ANames.ContainsKey(RootIdent(N.ChildByField('lhs'))) and not (FLeavingIsFine and LeavesNext(N)) then Exit(True);
  end
  else if T = 'foreach' then
  begin
    if (N.NamedChildCount > 1) and (N.NamedChild(1).NodeType = 'identifier')
       and ANames.ContainsKey(LowerCase(Trim(Txt(N.NamedChild(1))))) then Exit(True);
  end
  else if (T = 'exprUnary') and not FLeavingIsFine then
  begin
    { `@X`, `@X.F`, `@X[I]` take the address of (part of) X, never of the index I
      (FPFIX24-2: `Stats(@Data[I], ..)` was read as a change of the loop variable I).
      `@P^.F` is storage behind P; any other operand with no leftmost identifier keeps the old any-mention test. }
    for I:= 0 to N.ChildCount - 1 do
      if N.Child(I).NodeType = 'kAt' then
      begin
        Root:= RootIdent(N.ChildByField('operand'));
        if Root <> '' then
        begin
          if ANames.ContainsKey(Root) then Exit(True);
        end
        else if (not ThroughPointer(N.ChildByField('operand'))) and MentionsAny(N, ANames) then Exit(True);
      end;
  end
  else if (T = 'exprCall') and AStrictCalls then
  begin
    Ent:= N.ChildByField('entity');
    Safe:= False;
    if (not Ent.IsNull) and (Ent.NodeType = 'identifier') then
    begin
      Cn:= LowerCase(Trim(Txt(Ent)));
      for Pure in PURE_ARG_ROUTINES do
        if Pure = Cn then Safe:= True;
    end;
    if (not Safe) and MentionsAny(N.ChildByField('args'), ANames) then Exit(True);
  end;
  for I:= 0 to N.NamedChildCount - 1 do
    if BodyModifies(N.NamedChild(I), ANames, AStrictCalls) then Exit(True);
end;

{ 2.8, for-bound-modified-in-body: the statement N stands in is followed by one that leaves the loop (Break, Exit, raise).
  2.9 W52: a Break in an inner loop leaves only that one, and a raise that an except part inside the loop catches leaves none. }
function TCfRun.LeavesNext(const N: TTSNode): Boolean;
var
  Stmt, Up, Next: TTSNode;
  I             : Integer;
  Seen          : Boolean;

  { a node of one of the kinds stands around N, inside the loop under check }
  function InsideOf(const AKinds: array of string): Boolean;
  begin
    var Outer: TTSNode:= N.Parent;
    while (not Outer.IsNull) and (Outer.StartByte > FForChecked.StartByte) do
    begin
      if MatchStr(Outer.NodeType, AKinds) then
      begin
        if Outer.NodeType <> 'try' then Exit(True);
        for var K: Integer:= 0 to Outer.ChildCount - 1 do
          if (Outer.Child(K).NodeType = 'kExcept') and (Outer.Child(K).StartByte > N.StartByte) then Exit(True);
      end;
      Outer:= Outer.Parent;
    end;
    Result:= False;
  end;

begin
  Result:= False;
  Stmt:= N;
  if (not Stmt.Parent.IsNull) and (Stmt.Parent.NodeType = 'statement') then Stmt:= Stmt.Parent;
  Up:= Stmt.Parent;
  if Up.IsNull then Exit;
  Seen:= False;
  for I:= 0 to Up.NamedChildCount - 1 do
  begin
    Next:= Up.NamedChild(I);
    if Seen and not IsTrivia(Next) then
    begin
      if Next.NodeType = 'raise' then Exit(not InsideOf(['try']));
      if BareWord(Next, 'Break') then Exit(not InsideOf(['for', 'foreach', 'while', 'repeat']));
      Exit(BareWord(Next, 'Exit') or (CallNameOf(Next) = 'exit'));
    end;
    if Next = Stmt then Seen:= True;
  end;
end;

{ True when the code under N holds Inc / Dec / Include / Exclude whose first argument is one of ANames. }
function TCfRun.BodyIncDec(const N: TTSNode; ANames: TDictionary<string, Boolean>): Boolean;
var
  I      : Integer;
  Cn     : string;
  Args   : TTSNode;
begin
  Result:= False;
  if N.IsNull then Exit;
  Cn:= CallNameOf(N);
  if (Cn = 'inc') or (Cn = 'dec') or (Cn = 'include') or (Cn = 'exclude') then
  begin
    Args:= N.NamedChild(0).ChildByField('args');
    if (not Args.IsNull) and (Args.NamedChildCount > 0)
       and ANames.ContainsKey(RootIdent(Args.NamedChild(0))) and not (FLeavingIsFine and LeavesNext(N)) then Exit(True);
  end;
  for I:= 0 to N.NamedChildCount - 1 do
    if BodyIncDec(N.NamedChild(I), ANames) then Exit(True);
end;

{ Collects the identifiers of a side-effect-free condition into ANames. Returns False
  as soon as the condition holds anything but identifiers, literals and operators
  (calls, member access, subscripts and so on may read changing state). }
{ True for a call of a bare-identifier RTL routine that only reads its arguments (COND_PURE_ROUTINES). }
function TCfRun.IsPureCondCall(const N: TTSNode): Boolean;
var
  Ent : TTSNode;
  Name: string;
  Pure: string;
begin
  Result:= False;
  Ent:= N.ChildByField('entity');
  if Ent.IsNull or (Ent.NodeType <> 'identifier') then Exit;
  Name:= LowerCase(Trim(Txt(Ent)));
  for Pure in COND_PURE_ROUTINES do
    if Pure = Name then Exit(True);
end;

function TCfRun.CollectCondIdents(const N: TTSNode; ANames: TDictionary<string, Boolean>): Boolean;
var
  I: Integer;
  T: string;
begin
  Result:= True;
  T:= N.NodeType;
  if T = 'identifier' then
    ANames.AddOrSetValue(LowerCase(Trim(Txt(N))), True)
  else if T = 'exprArgNamed' then
    Result:= CollectCondIdents(ArgValueNode(N), ANames)  // the label is no read of a same-named local
  else if T = 'exprCall' then
    Result:= IsPureCondCall(N) and CollectCondIdents(N.ChildByField('args'), ANames)  // a read-only RTL call adds only its arguments
  else if T = 'exprArgs' then
  begin
    for I:= 0 to N.NamedChildCount - 1 do
      if not CollectCondIdents(N.NamedChild(I), ANames) then Exit(False);
  end
  else if (T = 'exprBinary') or (T = 'exprUnary') or (T = 'exprParens')  // dl:ok boolean-expression-complexity@eef4 -- REVIEWED 2026-10-27: flat node-type whitelist, each operand independent
          or (T = 'literalNumber') or (T = 'literalString') or IsTrivia(N) then
  begin
    for I:= 0 to N.NamedChildCount - 1 do
      if not CollectCondIdents(N.NamedChild(I), ANames) then Exit(False);
  end
  else
    Result:= False;
end;

{ Names declared by the routine N (parameters, var blocks, inline vars) into FLocals. }
procedure TCfRun.CollectLocals(const N: TTSNode);
var
  I, J: Integer;
  C   : TTSNode;
begin
  for I:= 0 to N.NamedChildCount - 1 do
  begin
    C:= N.NamedChild(I);
    if (C.NodeType = 'declVar') or (C.NodeType = 'declArg') then
    begin
      for J:= 0 to C.NamedChildCount - 1 do
        if C.NamedChild(J).NodeType = 'identifier' then
          FLocals.AddOrSetValue(LowerCase(Trim(Txt(C.NamedChild(J)))), True);
    end
    else
      CollectLocals(C);
  end;
end;

{ Method name (text after the last dot) of a routine header, and the lower-cased
  whole name used as the overload key. }
function TCfRun.ProcKey(const AHeader: TTSNode; out AMethod: string): string;
var
  Nm: TTSNode;
  P : Integer;
begin
  AMethod:= '';
  Result := '';
  if AHeader.IsNull then Exit;
  Nm:= AHeader.ChildByField('name');
  if Nm.IsNull then Exit;
  Result:= LowerCase(StringReplace(Trim(Txt(Nm)), ' ', '', [rfReplaceAll]));
  P:= LastDelimiter('.', Result);
  AMethod:= Copy(Result, P + 1, MaxInt);
end;

procedure TCfRun.CountProcs(const N: TTSNode);
var
  I   : Integer;
  Key : string;
  M   : string;
  Cnt : Integer;
begin
  if (N.NodeType = 'declProc') and ContainsText(Txt(N), 'overload') then
  begin
    ProcKey(N, M);
    FOverloads.AddOrSetValue(M, True);
  end;
  if N.NodeType = 'defProc' then
  begin
    Key:= ProcKey(N.ChildByField('header'), M);
    if Key <> '' then
    begin
      if not FProcCount.TryGetValue(Key, Cnt) then Cnt:= 0;
      FProcCount.AddOrSetValue(Key, Cnt + 1);
    end;
  end;
  for I:= 0 to N.NamedChildCount - 1 do CountProcs(N.NamedChild(I));
end;

{ Bare Exit / Halt / Abort / raise: nothing after it in the routine runs. }
function TCfRun.IsExitStmt(const S: TTSNode): Boolean;
var
  Cn: string;
begin
  Cn:= CallNameOf(S);
  Result:= (S.NodeType = 'raise') or BareWord(S, 'Exit') or BareWord(S, 'Abort')  // dl:ok boolean-expression-complexity@ae0e -- REVIEWED 2026-10-27: flat list of routine-leaving statement shapes
    or (Cn = 'exit') or (Cn = 'halt') or (Cn = 'abort') or (Cn = 'runerror');
end;

{ The first call to AName (bare or via Self) that is evaluated unconditionally
  inside expression N, or a null node. Short-circuit operands and the ternary are not entered. }
function TCfRun.ExprCallsSelf(const N: TTSNode; const AName: string; AIsFunc: Boolean): TTSNode;  // dl:ok too-many-exit-points@2efa -- REVIEWED 2026-12-27 INT29: now too-many-exit-points 11, more branches of the same kind, the reason stands; REVIEWED 2026-10-27, re-checked 2026-11-12 (152b INT2, GF1 named-arg unwrap): early-out guards of a recursive tree search; a single exit would nest every guard
var
  I      : Integer;
  Ent, R : TTSNode;
  Op     : string;
begin
  Result:= Default(TTSNode);
  if N.IsNull then Exit;
  if N.NodeType = 'exprArgNamed' then Exit(ExprCallsSelf(ArgValueNode(N), AName, AIsFunc));  // the label is not a read
  if N.NodeType = 'identifier' then
  begin
    if AIsFunc and TakesArguments(0) and (LowerCase(Trim(Txt(N))) = AName) then Exit(N);
    Exit;
  end;
  if N.NodeType = 'exprCall' then
  begin
    Ent:= N.ChildByField('entity');
    R:= N.ChildByField('args');
    var LFits: Boolean:= TakesArguments(if R.IsNull then 0 else R.NamedChildCount);
    if LFits and (not Ent.IsNull) and (Ent.NodeType = 'identifier') and (LowerCase(Trim(Txt(Ent))) = AName) then Exit(N);
    if LFits and (not Ent.IsNull) and (Ent.NodeType = 'exprDot')
       and SameText(Trim(Txt(Ent.ChildByField('lhs'))), 'Self')
       and (LowerCase(Trim(Txt(Ent.ChildByField('rhs')))) = AName) then Exit(N);
    Result:= ExprCallsSelf(N.ChildByField('args'), AName, AIsFunc);
    Exit;
  end;
  if N.NodeType = 'exprBinary' then
  begin
    Op:= LowerCase(Trim(Txt(N.ChildByField('operator'))));
    if (Op = 'and') or (Op = 'or') then Exit;
  end
  else if (N.NodeType = 'exprUnary') and (N.ChildByField('operator').NodeType = 'kAt') then
    Exit  { the address of the routine }
  else if (N.NodeType <> 'exprUnary') and (N.NodeType <> 'exprParens') and (N.NodeType <> 'exprArgs') then
    Exit;
  for I:= 0 to N.NamedChildCount - 1 do
  begin
    R:= ExprCallsSelf(N.NamedChild(I), AName, AIsFunc);
    if not R.IsNull then Exit(R);
  end;
end;

{ 2.12, infinite-loop-no-exit: a try around the loop N in the same routine. Code after an endless loop, an except or a finally
  part, has a sense only when a called routine ends the loop by an exception (CheckTerminate, Abort). }
class function TCfRun.EndsByException(const N: TTSNode): Boolean;
begin
  var Outer: TTSNode:= N.Parent;
  while not Outer.IsNull and not MatchStr(Outer.NodeType, ['defProc', 'lambda']) do
  begin
    if Outer.NodeType = 'try' then Exit(True);
    Outer:= Outer.Parent;
  end;
  Result:= False;
end;

{ loop-condition-invariant (while) and infinite-loop-no-exit (while True). }
procedure TCfRun.CheckWhile(const N: TTSNode);
var
  Cond, Body: TTSNode;
begin
  Cond:= N.ChildByField('condition');
  Body:= N.ChildByField('body');
  if Cond.IsNull or Body.IsNull then Exit;
  if Cond.NodeType = 'kTrue' then
  begin
    if not HasExit(Body, 0) and not EndsByException(N) then
      EmitAt(N, 'infinite-loop-no-exit',
        'while True loop has no Break, Exit, raise or Halt -- it can never end', 'warning');
    Exit;
  end;
  CheckInvariantCond(N, Cond, Body, False);
end;

{ loop-condition-invariant for while (AIsRepeat False) and repeat ... until (True): the condition reads
  only routine locals / parameters (and read-only RTL calls over them) that the body never changes. }
procedure TCfRun.CheckInvariantCond(const N, ACond, ABody: TTSNode; AIsRepeat: Boolean);
var
  Names   : TDictionary<string, Boolean>;
  Nm      : string;
  AllLocal: Boolean;
begin
  if FNested or HasExit(ABody, 0) then Exit;
  Names:= TDictionary<string, Boolean>.Create;
  try
    if (not CollectCondIdents(ACond, Names)) or (Names.Count = 0) then Exit;
    AllLocal:= True;
    for Nm in Names.Keys do
      if not FLocals.ContainsKey(Nm) then AllLocal:= False;
    if AllLocal and (not BodyModifies(ABody, Names, True)) then
      EmitAt(N, 'loop-condition-invariant',
        if AIsRepeat then 'Until condition only reads variables the loop body never changes -- the loop never ends or runs just once'
        else 'Loop condition only reads variables the loop body never changes -- the loop never ends or never runs',
        'warning');
  finally
    Names.Free;
  end;
end;

{ infinite-loop-no-exit (repeat ... until False). }
procedure TCfRun.CheckRepeat(const N: TTSNode);
var
  Cond, Body: TTSNode;
begin
  Cond:= N.ChildByField('condition');
  Body:= N.ChildByField('body');
  if Cond.IsNull or Body.IsNull then Exit;
  if Cond.NodeType <> 'kFalse' then
  begin
    CheckInvariantCond(N, Cond, Body, True);
    Exit;
  end;
  if not HasExit(Body, 0) and not EndsByException(N) then
    EmitAt(N, 'infinite-loop-no-exit',
      'repeat ... until False loop has no Break, Exit, raise or Halt -- it can never end', 'warning');
end;

{ for-bound-modified-in-body: the loop variable or a plain-identifier bound is changed in the body.
  A bound that contains a call (Length(A), High(A), List.Count) is skipped: an element write
  A[I] := .. in the body is no change of the bound, and the root-name match cannot tell them apart. }
procedure TCfRun.CheckFor(const N: TTSNode);

  function HasCall(const X: TTSNode): Boolean;
  var
    K: Integer;
  begin
    if X.NodeType = 'exprCall' then Exit(True);
    for K:= 0 to X.NamedChildCount - 1 do
      if HasCall(X.NamedChild(K)) then Exit(True);
    Result:= False;
  end;

var
  Start, EndE, Body: TTSNode;
  Loopvar          : string;
  Names            : TDictionary<string, Boolean>;
  Bounds           : TDictionary<string, Boolean>;
  Nm               : string;
begin
  Start:= N.ChildByField('start');
  EndE := N.ChildByField('end');
  Body := N.ChildByField('body');
  if Start.IsNull or EndE.IsNull or Body.IsNull or (Start.NodeType <> 'assignment') then Exit;
  Loopvar:= RootIdent(Start.ChildByField('lhs'));
  Names := TDictionary<string, Boolean>.Create;
  Bounds:= TDictionary<string, Boolean>.Create;
  try
    if Loopvar <> '' then Names.AddOrSetValue(Loopvar, True);
    if (not HasCall(EndE)) and CollectCondIdents(EndE, Bounds) then
      for Nm in Bounds.Keys do Names.AddOrSetValue(Nm, True);
    { Same shape as the invariant rule: assignments, address-of, with. A call that merely
      receives the name is NOT a finding here (Inc / Dec are handled below). }
    FForChecked:= N;
    FLeavingIsFine:= True;
    if (Names.Count > 0) and (BodyModifies(Body, Names, False) or BodyIncDec(Body, Names)) then
      EmitAt(N, 'for-bound-modified-in-body',
        'The for-loop variable or its upper/lower bound is changed in the body -- the bounds are evaluated once, so the change does not alter the iteration count',
        'warning');
  finally
    FLeavingIsFine:= False;
    Bounds.Free;
    Names.Free;
  end;
end;

{ True when ABranch is AWord and nothing else, with or without begin..end. }
function TCfRun.IsOnly(const ABranch: TTSNode; const AWord: string): Boolean;
var
  L: TList<TTSNode>;
begin
  L:= TList<TTSNode>.Create;
  try
    Stmts(ABranch, L);
    Result:= (L.Count = 1) and BareWord(L[0], AWord);
  finally
    L.Free;
  end;
end;

{ redundant-continue-exit: AWord as the last statement of ABody, or (2.9) of a branch of the if that is the last
  statement: nothing follows the if, so leaving there does nothing either. Not when the word is all there is before an
  else: `if A then Continue else if B then ..` needs a statement there and says that A is done. AEndLine is the last row of
  the routine or loop. }
procedure TCfRun.CheckTail(const ABody: TTSNode; const AWord, AMessage: string; AEndLine: Integer);
var
  Last, Branch: TTSNode;
begin
  Last:= LastStmt(ABody);
  while (not Last.IsNull) and (Last.NodeType = 'statement') and (Last.NamedChildCount = 1) and MatchStr(Last.NamedChild(0).NodeType, ['if', 'ifElse', 'block']) do
    Last:= Last.NamedChild(0);
  if Last.IsNull then Exit;
  if BareWord(Last, AWord) then
  begin
    { code of another conditional branch behind it: in that build the word does something }
    if TAstParseCache.InactiveText(FFile, Integer(Last.EndPoint.Row) + 1, AEndLine) = '' then
      EmitAt(Last, 'redundant-continue-exit', AMessage, 'hint');
  end
  else if Last.NodeType = 'block' then CheckTail(Last, AWord, AMessage, AEndLine)
  else if (Last.NodeType = 'if') or (Last.NodeType = 'ifElse') then
  begin
    Branch:= Last.ChildByField('then');
    if Last.ChildByField('else').IsNull or not IsOnly(Branch, AWord) then CheckTail(Branch, AWord, AMessage, AEndLine);
    CheckTail(Last.ChildByField('else'), AWord, AMessage, AEndLine);
  end;
end;

{ redundant-continue-exit (loop part): Continue as the last statement of a loop body. }
procedure TCfRun.CheckLoopTail(const N: TTSNode);
begin
  CheckTail(N.ChildByField('body'), 'Continue', 'Continue as the last statement of the loop body does nothing', Integer(N.EndPoint.Row) + 1);
end;

{ True when the last statement of ABranch leaves: Exit / Break / Continue / raise. }
function TCfRun.BranchLeaves(const ABranch: TTSNode): Boolean;
var
  Last: TTSNode;
begin
  Last:= LastStmt(ABranch);
  if Last.IsNull then Exit(False);
  Result:= BareWord(Last, 'Exit') or BareWord(Last, 'Break') or BareWord(Last, 'Continue')
    or (Last.NodeType = 'raise') or (CallNameOf(Last) = 'exit');
end;

{ else-after-exit, 1.67 FP-F1 (MEASURE-ON chain-outer-arm-falls-through, 16 of 42 samples): False when N is an
  ARM of an else-if chain -- `if A then X else if B then Exit else Y` -- and an earlier arm (X) falls through.
  There the else is not needless: without it Y also runs after X, so the rule must not claim it and the autofix
  must not drop it. Walks up while N sits in the else field of an enclosing if-else (wrapper nodes that start at
  the same byte are skipped). True when every earlier arm leaves, or when N is no chain arm at all. }
function TCfRun.ChainArmsLeave(const N: TTSNode): Boolean;
var
  Cur, P, ElseN: TTSNode;
  IsArm        : Boolean;
begin
  Cur:= N;
  repeat
    P:= Cur.Parent;
    while (not P.IsNull) and (P.StartByte = Cur.StartByte) do P:= P.Parent;
    IsArm:= (not P.IsNull) and (P.NodeType = 'ifElse');
    if IsArm then
    begin
      ElseN:= P.ChildByField('else');
      IsArm:= (not ElseN.IsNull) and (ElseN.StartByte = Cur.StartByte);
    end;
    if IsArm and (not BranchLeaves(P.ChildByField('then'))) then Exit(False);
    Cur:= P;
  until not IsArm;
  Result:= True;
end;

{ else-after-exit: then-branch ends in Exit / Break / Continue / raise, so the else is needless nesting --
  unless the if is an arm of an else-if chain whose earlier arm falls through (ChainArmsLeave). }
procedure TCfRun.CheckIfElse(const N: TTSNode);
var
  C: TTSNode;
  I: Integer;
begin
  if (not BranchLeaves(N.ChildByField('then'))) or (not ChainArmsLeave(N)) then Exit;
  for I:= 0 to N.ChildCount - 1 do
  begin
    C:= N.Child(I);
    if C.NodeType = 'kElse' then
    begin
      EmitAt(C, 'else-after-exit',
        'The then-branch always leaves (Exit / Break / Continue / raise) -- the else is unnecessary nesting', 'hint');
      Exit;
    end;
  end;
end;

{ The self-call that every run of the statement list N makes; a null node when a run can end or leave without one. }
function TCfRun.ListCallsSelf(const N: TTSNode; const AName: string; AIsFunc: Boolean): TTSNode;
var
  L   : TList<TTSNode>;
  S   : TTSNode;
  Stop: Boolean;
begin
  Result:= Default(TTSNode);
  L:= TList<TTSNode>.Create;
  try
    Stmts(N, L);
    for S in L do
    begin
      Result:= StatementCallsSelf(S, AName, AIsFunc, Stop);
      if Stop or not Result.IsNull then Exit;
    end;
  finally
    L.Free;
  end;
end;

{ The self-call that every run of the statement S makes. AStop: the statements after S may not run, or cannot be judged.
  2.8 PALGAP28: both branches of an if..else, the body of a try, the condition, and statements after an if, case or loop that cannot
  leave the routine; before, the first statement that was no plain call or assignment ended the search. }
function TCfRun.StatementCallsSelf(const S: TTSNode; const AName: string; AIsFunc: Boolean; out AStop: Boolean): TTSNode;  // dl:ok too-many-exit-points@3dfe -- REVIEWED 2026-12-25 PALGAP28: one exit per kind of statement; a result variable would only hide which kind ended the search
var
  C, Other: TTSNode;
begin
  Result:= Default(TTSNode);
  AStop := False;
  if S.NodeType = 'assignment' then Exit(ExprCallsSelf(S.ChildByField('rhs'), AName, AIsFunc));
  if MatchStr(S.NodeType, ['block', 'statements']) then
  begin
    Result:= ListCallsSelf(S, AName, AIsFunc);
    AStop := HasExit(S, 0);
    Exit;
  end;
  if (S.NodeType = 'statement') and (S.NamedChildCount > 0) then
  begin
    C:= S.NamedChild(0);
    if (not AIsFunc) and TakesArguments(0) and (C.NodeType = 'identifier') and (LowerCase(Trim(Txt(C))) = AName) then Exit(C);
    if (not AIsFunc) and TakesArguments(0) and (C.NodeType = 'exprDot') and SameText(Trim(Txt(C.ChildByField('lhs'))), 'Self')
       and (LowerCase(Trim(Txt(C.ChildByField('rhs')))) = AName) then Exit(C);
    AStop := IsExitStmt(S);
    Exit(ExprCallsSelf(C, AName, AIsFunc));
  end;
  if MatchStr(S.NodeType, ['if', 'ifElse']) then
  begin
    Result:= ExprCallsSelf(S.ChildByField('condition'), AName, AIsFunc);
    if (not Result.IsNull) or (S.NodeType = 'if') then
    begin
      AStop:= HasExit(S, 0);
      Exit;
    end;
    Result:= ListCallsSelf(S.ChildByField('then'), AName, AIsFunc);
    Other := ListCallsSelf(S.ChildByField('else'), AName, AIsFunc);
    if Result.IsNull or Other.IsNull then Result:= Default(TTSNode);
    AStop:= HasExit(S, 0);
    Exit;
  end;
  if S.NodeType = 'try' then Result:= ListCallsSelf(S.ChildByField('try'), AName, AIsFunc);
  AStop:= HasExit(S, 0) or not (IsLoop(S) or MatchStr(S.NodeType, ['try', 'case']));
end;

{ True when a call with ACount arguments fits the routine under check; a routine of another unit can have the same name. }
function TCfRun.TakesArguments(ACount: Integer): Boolean;
begin
  Result:= InRange(ACount, FSelfMin, FSelfMax);
end;

procedure TCfRun.CountParameters(const AHeader: TTSNode);
var
  Args, Arg: TTSNode;
  I, J, Names: Integer;
begin
  FSelfMin:= 0;
  FSelfMax:= 0;
  Args:= AHeader.ChildByField('args');
  if Args.IsNull then Exit;
  for I:= 0 to Args.NamedChildCount - 1 do
  begin
    Arg:= Args.NamedChild(I);
    if Arg.NodeType <> 'declArg' then Continue;
    Names:= 0;
    for J:= 0 to Arg.NamedChildCount - 1 do
      if Arg.NamedChild(J).NodeType = 'identifier' then Inc(Names);
    Inc(FSelfMax, Names);
    if Arg.ChildByField('defaultValue').IsNull then Inc(FSelfMin, Names);
  end;
end;

{ True when a routine nested in ANode has the name AName: a call of that name reaches the nested one. }
function TCfRun.HasInnerNamed(const ANode: TTSNode; const AName: string): Boolean;
var
  I: Integer;
  C: TTSNode;
  M: string;
begin
  Result:= False;
  for I:= 0 to ANode.NamedChildCount - 1 do
  begin
    C:= ANode.NamedChild(I);
    if C.NodeType <> 'defProc' then Continue;
    ProcKey(C.ChildByField('header'), M);
    if (M = AName) or HasInnerNamed(C, AName) then Exit(True);
  end;
end;

{ 2.8 PREC28-B, a call of an overloaded name: `F(@A, @B)` and `F(PChar(S))` may go to the overload with as many
  parameters. Only a call whose arguments are parameters of this routine, handed on as they are, is this routine (2.12:
  Decode(LStream) with a local stream goes to the overload for streams). }
function TCfRun.HandsOnNames(const AHit, AHeader: TTSNode): Boolean;
var
  Args: TTSNode;
  I   : Integer;
begin
  Result:= True;
  if AHit.NodeType <> 'exprCall' then Exit;
  Args:= AHit.ChildByField('args');
  if Args.IsNull then Exit;
  var Declared: TArray<string>:= Txt(AHeader.ChildByField('args')).Split([' ', ',', ':', ';', '(', ')', #13, #10]);
  for I:= 0 to Args.NamedChildCount - 1 do
    if not IsTrivia(Args.NamedChild(I)) and ((Args.NamedChild(I).NodeType <> 'identifier')
      or not MatchText(Txt(Args.NamedChild(I)), Declared)) then Exit(False);
end;

{ redundant-continue-exit (routine part) and unconditional-recursion. }
procedure TCfRun.CheckProc(const N: TTSNode);
var
  Header, Body, Hit      : TTSNode;
  Key, Method            : string;
  IsFunc                 : Boolean;
  L                      : TList<TTSNode>;
  Cnt                    : Integer;
begin
  Header:= N.ChildByField('header');
  Body  := N.ChildByField('body');
  if Body.IsNull or (Body.NodeType <> 'block') then Exit;
  L:= TList<TTSNode>.Create;
  try
    Stmts(Body, L);
    if L.Count = 0 then Exit;
    CheckTail(Body, 'Exit', 'Exit as the last statement of the routine does nothing', Integer(Body.EndPoint.Row) + 1);

    Key:= ProcKey(Header, Method);
    if (Key = '') or (not FProcCount.TryGetValue(Key, Cnt)) or (Cnt <> 1) then Exit;
    { a local, a parameter or a nested routine with the name of the routine: the name does not mean this routine }
    if FLocals.ContainsKey(Method) or HasInnerNamed(N, Method) then Exit;
    IsFunc:= (not Header.IsNull) and (not Header.ChildByField('type').IsNull);
    { 2.8 PREC28-B: a class operator is no routine a call by name can reach: 'Equal(A, B)' in it is a free function }
    if StartsText('class operator', Trim(Txt(Header))) then Exit;
    CountParameters(Header);
    Hit:= ListCallsSelf(Body, Method, IsFunc);
    if (not Hit.IsNull) and (HandsOnNames(Hit, Header) or not FOverloads.ContainsKey(Method)) then
      EmitAt(Hit, 'unconditional-recursion',
        Format('"%s" calls itself on every path through its body -- the recursion has no base case', [Method]),
        'warning');
  finally
    L.Free;
  end;
end;

procedure TCfRun.Visit(const N: TTSNode);
var
  I        : Integer;
  T        : string;
  SavedNest: Boolean;
  Saved    : TDictionary<string, Boolean>;
begin
  if N.IsNull then Exit;
  T:= N.NodeType;
  SavedNest:= FNested;
  Saved    := nil;
  if T = 'defProc' then
  begin
    Saved  := FLocals;
    FLocals:= TDictionary<string, Boolean>.Create;
    CollectLocals(N);
    FNested:= HasNested(N);
    CheckProc(N);
  end
  else if T = 'while' then
  begin
    CheckWhile(N);
    CheckLoopTail(N);
  end
  else if T = 'repeat' then
  begin
    CheckRepeat(N);
    CheckLoopTail(N);
  end
  else if T = 'for' then
  begin
    CheckFor(N);
    CheckLoopTail(N);
  end
  else if T = 'foreach' then
    CheckLoopTail(N)
  else if T = 'ifElse' then
    CheckIfElse(N);
  try
    for I:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I));
  finally
    if Saved <> nil then
    begin
      FLocals.Free;
      FLocals:= Saved;
    end;
    FNested:= SavedNest;
  end;
end;

function TCfRun.Run(const ARoot: TTSNode): TArray<TLintFinding>;
begin
  CountProcs(ARoot);
  Visit(ARoot);
  Result:= FFindings.ToArray;
end;

class function TControlFlowChecker.Check(const AFile: string; const ACfg: TLintConfig;  // dl:ok unused-parameter@27ab -- REVIEWED 2026-10-27: signature fixed by the shared checker shape (LINT_GATE_CONTROL_FLOW call sites); the rules are store-free and threshold-free
  const AStore: ISymbolStore; AFileId: Int64): TArray<TLintFinding>;  // dl:ok unused-parameter@255c -- signature fixed by the shared checker shape; the rules are store-free
var
  PF : TParsedFile;
  Run: TCfRun;
begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Run:= TCfRun.Create(AFile, PF.Src);
  try
    Result:= Run.Run(PF.Tree.RootNode);
  finally
    Run.Free;
  end;
end;

end.
