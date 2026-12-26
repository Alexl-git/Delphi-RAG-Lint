unit DRagLint.V290.OtherShapes;

{ Shapes that two rules of older units did not see or saw twice. Every finding goes out under the id of the rule that owns the
  message, so this provider adds no row to the catalog:
    double-free   -- freed in an except part that raises again, and once more by the finally around it
    needless-exit -- a plain Exit at the end of a routine, when redundant-continue-exit does not report the same line }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

type
  /// <summary>More shapes for rules that exist already.</summary>
  /// <remarks>Stateless. Each shape is described at its check in the implementation.</remarks>
  TV290OtherShapes = class
  public
    /// <summary>Names the rules this provider also reports for.</summary>
    /// <param name="ADecls">Receives one declaration per rule; none of them adds a catalog row.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Runs the shapes of every enabled rule on one unit.</summary>
    /// <param name="ACtx">The file being linted; the stores may be nil.</param>
    /// <returns>The findings; nil for a file that does not parse.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.V210.BugShape.Support
  , DRagLint.V210.RecordFacts
  ;

const
  RULE_DOUBLE_FREE   = 'double-free';
  RULE_NEEDLESS_EXIT = 'needless-exit';
  RULE_TAIL_JUMP     = 'redundant-continue-exit';
  MSG_FREED_TWICE = 'Object "%s" is freed twice (double free): the raise below leaves through the finally, which frees it again on ' +
    'line %d. Drop this Free.';
  MSG_EXIT = 'Exit as the last statement of the routine does nothing: remove it';
  N_IDENT     = 'identifier';
  N_ASSIGN    = 'assignment';
  N_CALL      = 'exprCall';
  N_DOT       = 'exprDot';
  N_STATEMENT = 'statement';
  N_COMMENT   = 'comment';
  N_TRY       = 'try';
  N_LAMBDA    = 'lambda';
  N_ROUTINE   = 'defProc';
  N_BLOCK     = 'block';
  F_LHS       = 'lhs';
  F_RHS       = 'rhs';
  F_ENTITY    = 'entity';
  F_ARGS      = 'args';
  F_BODY      = 'body';
  F_TRY       = 'try';
  FREE_NAMES: array[0..2] of string = ('free', 'destroy', 'disposeof');

{ The statement inside a `statement` wrapper. }
function Unwrapped(const ANode: TTSNode): TTSNode;
begin
  Result:= ANode;
  while (not Result.IsNull) and (Result.NodeType = N_STATEMENT) and (Result.NamedChildCount = 1) do Result:= Result.NamedChild(0);
end;

{ ---- double-free ---- }

{ The local variable a statement `X.Free` frees; a null node for every other statement. }
function FreedLocal(AUnit: TBugShapeUnit; const AStatement: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  var LCall: TTSNode:= Unwrapped(AStatement);
  if (not LCall.IsNull) and (LCall.NodeType = N_CALL) and (TBugShapeUnit.ArgCount(LCall) = 0) then LCall:= LCall.ChildByField(F_ENTITY);
  if LCall.IsNull or (LCall.NodeType <> N_DOT) or not MatchStr(AUnit.Key(LCall.ChildByField(F_RHS)), FREE_NAMES) then Exit;
  var LName: TTSNode:= LCall.ChildByField(F_LHS);
  if (not LName.IsNull) and (LName.NodeType = N_IDENT) and AUnit.IsLocalName(LName) then Result:= LName;
end;

{ True when a statement between the bytes AFrom and ATo in ANode may give AName another value: an assignment to it, or a call that
  gets it as an argument. }
function MayChange(AUnit: TBugShapeUnit; const ANode: TTSNode; const AName: string; AFrom, ATo: Cardinal): Boolean;
begin
  Result:= False;
  for var LStore: TTSNode in NodesBelow(ANode, N_ASSIGN) do
    if (LStore.StartByte >= AFrom) and (LStore.StartByte < ATo) and (AUnit.Key(LStore.ChildByField(F_LHS)) = AName) then Exit(True);
  for var LCall: TTSNode in NodesBelow(ANode, N_CALL) do
  begin
    if (LCall.StartByte < AFrom) or (LCall.StartByte >= ATo) then Continue;
    for var I: Integer:= 0 to TBugShapeUnit.ArgCount(LCall) - 1 do
      if AUnit.Key(TBugShapeUnit.Arg(LCall, I)) = AName then Exit(True);
  end;
end;

{ The statement of the finally part of ATry that frees AName: X.Free or FreeAndNil(X) at the top level of the part. A null node
  when there is none. }
function FinalFree(AUnit: TBugShapeUnit; const ATry: TTSNode; const AName: string): TTSNode;
begin
  Result:= Default(TTSNode);
  var LPart: TTSNode:= ShapeChild(ATry, 'kFinally');
  if LPart.IsNull then Exit;
  LPart:= LPart.NextNamedSibling;
  while (not LPart.IsNull) and (LPart.NodeType <> 'kEnd') do
  begin
    { the statements stand under a list node of their own, or straight under the try }
    if LPart.NodeType = 'statements' then
    begin
      LPart:= LPart.NamedChild(0);
      Continue;
    end;
    if (AUnit.Key(FreedLocal(AUnit, LPart)) = AName) or EndsStr('freeandnil(' + AName + ')', AUnit.Key(Unwrapped(LPart))) then Exit(LPart);
    LPart:= LPart.NextNamedSibling;
  end;
end;

{ True when ANode stands in the except part of ATry. }
function InExceptPart(const ATry, ANode: TTSNode): Boolean;
begin
  var LMark: TTSNode:= ShapeChild(ATry, 'kExcept');
  Result:= (not LMark.IsNull) and (ANode.StartByte >= LMark.EndByte);
end;

{ The finally statement that frees AName after the raise ARaise has left the except part around it; a null node when there is none. }
function FreedOnTheWayOut(AUnit: TBugShapeUnit; const ARaise: TTSNode; const AName: string): TTSNode;
begin
  Result:= Default(TTSNode);
  var LLeft: Boolean:= False;   { the raise is out of an except part }
  var LUp: TTSNode:= ARaise.Parent;
  while (not LUp.IsNull) and not MatchStr(LUp.NodeType, [N_LAMBDA, N_ROUTINE]) do
  begin
    if LUp.NodeType = N_TRY then
      if InExceptPart(LUp, ARaise) then LLeft:= True
      else
      begin
        var LBody: TTSNode:= LUp.ChildByField(F_TRY);
        if LBody.IsNull or (ARaise.StartByte >= LBody.EndByte) then Exit;   { in a finally part }
        if not LLeft then Exit;                                               { the raise is caught before it leaves }
        Result:= FinalFree(AUnit, LUp, AName);
        if not Result.IsNull then
        begin
          if MayChange(AUnit, LUp, AName, ARaise.EndByte, Result.StartByte) then Result:= Default(TTSNode);
          Exit;
        end;
      end;
    LUp:= LUp.Parent;
  end;
end;

{ try try Use(X); except X.Free; raise; end; finally X.Free; end }
function CheckFreedBeforeRaise(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  for var LRaise: TTSNode in AUnit.Nodes('raise') do
  begin
    { the statements before the raise in its own list: each of them has run }
    var LBefore: TTSNode:= LRaise;
    while (not LBefore.Parent.IsNull) and (LBefore.Parent.NodeType = N_STATEMENT) do LBefore:= LBefore.Parent;
    LBefore:= LBefore.PrevNamedSibling;
    while not LBefore.IsNull do
    begin
      var LVariable: TTSNode:= FreedLocal(AUnit, LBefore);
      if not LVariable.IsNull then
      begin
        var LName: string:= AUnit.Key(LVariable);
        var LSecond: TTSNode:= FreedOnTheWayOut(AUnit, LRaise, LName);
        if (not LSecond.IsNull) and not MayChange(AUnit, LRaise.Parent, LName, LBefore.EndByte, LRaise.EndByte) then
          Result:= Result + [AUnit.Finding(RULE_DOUBLE_FREE, LBefore,
            Format(MSG_FREED_TWICE, [AUnit.Text(LVariable), TBugShapeUnit.LineOf(LSecond)]))];
      end;
      LBefore:= LBefore.PrevNamedSibling;
    end;
  end;
end;

{ ---- needless-exit ---- }

{ Exit; as the last statement of a routine. redundant-continue-exit names the same line, so this one speaks only when that one is off. }
function CheckPlainExit(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  if AUnit.Ctx.Cfg.IsEnabled(RULE_TAIL_JUMP) and AUnit.Ctx.Wants(RULE_TAIL_JUMP) and not SameText(AUnit.Ctx.FixAsked, RULE_NEEDLESS_EXIT) then Exit;
  for var LRoutine: TTSNode in AUnit.Nodes(N_ROUTINE) do
  begin
    var LBody: TTSNode:= LRoutine.ChildByField(F_BODY);
    if LBody.IsNull or (LBody.NodeType <> N_BLOCK) then Continue;
    var LLast: TTSNode:= LBody.NamedChild(LBody.NamedChildCount - 1);
    while (not LLast.IsNull) and MatchStr(LLast.NodeType, ['kEnd', N_COMMENT, 'pp']) do LLast:= LLast.PrevNamedSibling;
    if (not LLast.IsNull) and MatchStr(AUnit.Key(LLast), ['exit', 'exit;']) then
      Result:= Result + [AUnit.Finding(RULE_NEEDLESS_EXIT, LLast, MSG_EXIT)];
  end;
end;

{ ---- provider ---- }

class procedure TV290OtherShapes.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Host(RULE_DOUBLE_FREE));
  ADecls.Add(V151Host(RULE_NEEDLESS_EXIT));
end;

class function TV290OtherShapes.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;

  function Asked(const ARule: string): Boolean;
  begin
    Result:= (SameText(ACtx.NarrowRule, ARule) or ACtx.Cfg.IsEnabled(ARule)) and ACtx.Wants(ARule);
  end;

begin
  Result:= nil;
  var LParsed: TParsedFile:= TAstParseCache.Get(ACtx.Path);
  if (LParsed.Tree = nil) or (LParsed.Src = nil) then Exit;
  var LFreed: Boolean:= Asked(RULE_DOUBLE_FREE);
  var LExits: Boolean:= Asked(RULE_NEEDLESS_EXIT);
  if not (LFreed or LExits) then Exit;
  var LUnit: TBugShapeUnit:= TBugShapeUnit.Create(ACtx, LParsed.Src, LParsed.Tree.RootNode);
  try
    if LFreed then Result:= CheckFreedBeforeRaise(LUnit);
    if LExits then Result:= Result + CheckPlainExit(LUnit);
  finally
    LUnit.Free;
  end;
end;

end.
