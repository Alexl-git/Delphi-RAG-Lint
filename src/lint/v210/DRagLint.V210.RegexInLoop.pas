unit DRagLint.V210.RegexInLoop;

{ regex-created-in-loop (refactoring, hint): a TRegEx created in the body or condition of a loop from a pattern the loop does
  not change -- TRegEx.Create(P), or a static TRegEx.IsMatch / Match / Matches / Replace / Split(S, P), which creates one on
  every call. The RTL keeps no cache of compiled patterns. The pattern must be built from literals, constants and variables that
  nothing in the loop writes; anything else is not reported. Code in an anonymous method inside the loop is not judged, and
  (2.9) neither is a call whose pass is the last one: its value goes into an Exit or a raise, or a Break / Exit always follows. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;
const
  /// <summary>Rule id: a regular expression compiled again on every pass of a loop.</summary>
  RULE_REGEX_LOOP = 'regex-created-in-loop';

type
  /// <summary>Checker entry points of the rule; called by TV151Dispatch only.</summary>
  /// <remarks>
  /// Stateless; class methods only.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV210RegexInLoop = class
  public
    /// <summary>Declares the rule.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Reports every TRegEx created in a loop from an unchanging pattern.</summary>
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
  CATEGORY = 'refactoring';
  NEEDLE = 'tregex.';
  QUALIFIED = 'system.regularexpressions.';
  M_CREATE = 'create';
  { Static TRegEx methods that take (Input, Pattern, ..). }
  STATIC_METHODS: array[0..4] of string = ('ismatch', 'match', 'matches', 'replace', 'split');
  LOOPS: array[0..3] of string = ('while', 'repeat', 'for', 'foreach');
  LITERAL_PREFIX = 'literal';
  N_ARGS = 'exprArgs';
  PATTERN_ARG = 1;

{ The pattern argument of a call that compiles a TRegEx; a null node for any other call. }
function PatternOf(const AUnit: TV210Unit; const ACall: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  var LEntity: string:= AUnit.Low(ACall.ChildByField(V210_F_ENTITY));
  if LEntity.StartsWith(QUALIFIED) then Delete(LEntity, 1, Length(QUALIFIED));
  if not LEntity.StartsWith(NEEDLE) then Exit;
  Delete(LEntity, 1, Length(NEEDLE));
  var LArgs: TArray<TTSNode>:= V210Args(ACall);
  if (LEntity = M_CREATE) and (Length(LArgs) > 0) then Exit(LArgs[0]);
  if MatchStr(LEntity, STATIC_METHODS) and (Length(LArgs) > PATTERN_ARG) then Result:= LArgs[PATTERN_ARG];
end;

{ The innermost loop that runs ANode once per pass, up to the routine or anonymous method around it. }
function LoopAround(const ANode: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  var LInner: TTSNode:= ANode;
  var LUp: TTSNode:= ANode.Parent;
  while (not LUp.IsNull) and not MatchStr(LUp.NodeType, [V210_ROUTINE, V210_LAMBDA]) do
  begin
    if MatchStr(LUp.NodeType, LOOPS) then
    begin
      { the bounds and the collection of a for loop are evaluated once }
      var LOnce: Boolean:= MatchStr(LUp.NodeType, ['for', 'foreach']) and not V210Same(LUp.ChildByField(V210_F_BODY), LInner);
      if not LOnce then Exit(LUp);
    end;
    LInner:= LUp;
    LUp:= LUp.Parent;
  end;
end;

{ True when something in ALoop may write the variable AName: an assignment, the loop variable, an argument of a call. }
function WrittenIn(const AUnit: TV210Unit; const ALoop: TTSNode; const AName: string; const APattern: TTSNode): Boolean;
begin
  Result:= False;
  var LUses: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(ALoop, V210_IDENT, LUses);
    for var LUse: TTSNode in LUses do
    begin
      if (AUnit.Low(LUse) <> AName) or ((LUse.StartByte >= APattern.StartByte) and (LUse.EndByte <= APattern.EndByte)) then Continue;
      var LUp: TTSNode:= LUse.Parent;
      if LUp.NodeType = N_ARGS then Exit(True);
      if not MatchStr(LUp.NodeType, [V210_BINARY, V210_ASSIGN]) then Exit(True);
      if (LUp.NodeType = V210_ASSIGN) and V210Same(LUp.ChildByField(V210_F_LHS), LUse) then Exit(True);
    end;
  finally
    LUses.Free;
  end;
end;

{ True when ANode is built from literals and names the loop leaves alone. }
function Unchanging(const AUnit: TV210Unit; const ALoop, ANode, APattern: TTSNode): Boolean;
begin
  Result:= False;
  var LNode: TTSNode:= V210Unwrap(ANode);
  if LNode.IsNull then Exit;
  if LNode.NodeType.StartsWith(LITERAL_PREFIX) then Exit(True);
  if LNode.NodeType = V210_BINARY then
    Exit(Unchanging(AUnit, ALoop, LNode.ChildByField(V210_F_LHS), APattern) and
      Unchanging(AUnit, ALoop, LNode.ChildByField(V210_F_RHS), APattern));
  var LName: string:= AUnit.Name(LNode);
  if LName = '' then Exit;
  var LSymbol: TSymbol;
  if AUnit.Target(LNode, LSymbol) then Exit;
  Result:= not WrittenIn(AUnit, ALoop, LName, APattern);
end;

{ How the pass that evaluates a node ends. }
type
  TLoopLeave = (llStays, llBreak, llRoutine);

const
  { Nodes whose children run one after the other. }
  SEQUENCES: array[0..2] of string = ('block', 'statements', 'repeat');
  N_TRY = 'try';
  N_RAISE = 'raise';
  W_EXIT = 'exit';
  W_BREAK = 'break';
  W_CONTINUE = 'continue';
  WORD_ENDS: array[0..2] of string = ('', '(', ';');

{ True when the statement text AText is the word AWord alone or with an argument list. }
function IsLeaveWord(const AText, AWord: string): Boolean;
begin
  Result:= AText.StartsWith(AWord) and MatchStr(AText.Substring(Length(AWord)).Trim.Substring(0, 1), WORD_ENDS);
end;

{ True when ANode holds a Continue: the statements after it may not run. }
function MayContinue(const AUnit: TV210Unit; const ANode: TTSNode): Boolean;
begin
  if ANode.NodeType = V210_IDENT then Exit(AUnit.Low(ANode) = W_CONTINUE);
  Result:= False;
  for var LChild: TTSNode in V210Children(ANode) do
    if MayContinue(AUnit, LChild) then Exit(True);
end;

{ What the statement ANode does itself when it runs. A raise under a try inside the loop may be handled there, so it stays. }
function LeaveOf(const AUnit: TV210Unit; const ANode: TTSNode; AInTry: Boolean): TLoopLeave;
begin
  Result:= llStays;
  var LText: string:= AUnit.Low(ANode).Trim;
  if IsLeaveWord(LText, W_BREAK) then Result:= llBreak
  else if IsLeaveWord(LText, W_EXIT) or ((ANode.NodeType = N_RAISE) and not AInTry) then Result:= llRoutine;
end;

{ True when a try stands between ANode and ALoop. }
function UnderTry(const ANode, ALoop: TTSNode): Boolean;
begin
  Result:= False;
  var LUp: TTSNode:= ANode.Parent;
  while not (LUp.IsNull or V210Same(LUp, ALoop)) do
  begin
    if LUp.NodeType = N_TRY then Exit(True);
    LUp:= LUp.Parent;
  end;
end;

{ How the pass of ALoop that evaluates ANode ends: the value goes into an Exit or a raise, or a statement that always follows
  in the same block leaves the loop. Such a pass is the last one, so ANode is evaluated once for the whole loop. }
function PassEnd(const AUnit: TV210Unit; const ANode, ALoop: TTSNode): TLoopLeave;
begin
  Result:= llStays;
  var LInner: TTSNode:= ANode;
  while not (LInner.IsNull or V210Same(LInner, ALoop)) do
  begin
    var LTry: Boolean:= UnderTry(LInner, ALoop);
    if MatchStr(LInner.NodeType, [V210_CALL, V210_STATEMENT, N_RAISE]) then Result:= LeaveOf(AUnit, LInner, LTry);
    if Result <> llStays then Exit;
    var LUp: TTSNode:= LInner.Parent;
    if MatchStr(LUp.NodeType, SEQUENCES) then
    begin
      var LSure: Boolean:= not MayContinue(AUnit, LInner);
      for var LNext: TTSNode in V210Children(LUp) do
        if LSure and (LNext.StartByte >= LInner.EndByte) then
        begin
          Result:= LeaveOf(AUnit, LNext, LTry);
          if Result <> llStays then Exit;
          LSure:= not MayContinue(AUnit, LNext);
        end;
    end;
    LInner:= LUp;
  end;
end;

{ The innermost loop that evaluates ANode more than once; a null node when there is none. A Break leaves one loop only: the
  loop around it runs ANode again. }
function RepeatingLoop(const AUnit: TV210Unit; const ANode: TTSNode): TTSNode;
begin
  Result:= LoopAround(ANode);
  var LFrom: TTSNode:= ANode;
  while not Result.IsNull do
    case PassEnd(AUnit, LFrom, Result) of
      llStays: Exit;
      llBreak:
        begin
          LFrom:= Result;
          Result:= LoopAround(LFrom);
        end;
      llRoutine: Exit(Default(TTSNode));
    end;
end;

procedure Scan(const AUnit: TV210Unit; const AOut: TList<TLintFinding>);
begin
  var LCalls: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(AUnit.Root, V210_CALL, LCalls);
    for var LCall: TTSNode in LCalls do
    begin
      var LPattern: TTSNode:= PatternOf(AUnit, LCall);
      if LPattern.IsNull then Continue;
      var LLoop: TTSNode:= RepeatingLoop(AUnit, LCall);
      if LLoop.IsNull or not Unchanging(AUnit, LLoop, LPattern, LPattern) then Continue;
      AOut.Add(AUnit.Finding(RULE_REGEX_LOOP, V210_HINT, Format('%s compiles the same pattern on every pass of the loop at line %d. ' +
        'Create one TRegEx before the loop and call its methods', [AUnit.Text(LCall.ChildByField(V210_F_ENTITY)),
        Integer(LLoop.StartPoint.Row) + 1]), LCall.ChildByField(V210_F_ENTITY)));
    end;
  finally
    LCalls.Free;
  end;
end;

class procedure TV210RegexInLoop.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_REGEX_LOOP, CATEGORY, V210_HINT, 'A TRegEx created inside a loop from a pattern the loop does not change, ' +
    'by TRegEx.Create or by a static TRegEx.IsMatch / Match / Matches / Replace / Split: the pattern is compiled again on every ' +
    'pass. Create it once before the loop'));
end;

class function TV210RegexInLoop.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= V210Run(ACtx, RULE_REGEX_LOOP, [NEEDLE], Scan);
end;

end.
