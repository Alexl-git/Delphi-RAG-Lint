unit DRagLint.V290.ProofCallback;

{ exception-escapes-native-callback: a stdcall or cdecl routine whose address goes to code that is not Delphi, and an exception of the project
  that leaves it. Windows or a C library then sees a Delphi exception it cannot unwind: the program ends, or the library stays in a
  half-finished state.

  PROOF. A raise statement stands in the routine or in a routine it reaches through certain calls, and no try..except stands around the raise
  or around a call on the way. Every except block counts as one that catches.

  SILENT when the address goes only to routines of the project that have a body here (they are Delphi code) or into a variable outside
  the routine, and for methods of an interface or object: their address is taken by nobody. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V270.CallPaths
  ;

const
  /// <summary>Rule id: an exception leaves a routine that foreign code calls.</summary>
  RULE_NATIVE_CALLBACK = 'exception-escapes-native-callback';

/// <summary>Finds callbacks for foreign code that let an exception of the project out.</summary>
/// <param name="APaths">The call graph of the project.</param>
/// <returns>One finding per callback, on its body; the shortest way to a raise is named.</returns>
function CallbacksThatRaise(APaths: TCallPaths): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Storage.SQLite
  , DRagLint.V151.CMP.Support
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  , DRagLint.V290.ProofTree
  ;

const
  MAX_CALLS = 4;
  NO_STEP = -1;
  NO_PLACE = 0;
  N_RAISE = 'raise';
  N_ARGS  = 'exprArgs';
  N_VARS  = 'declVars';
  { The routine and where its address is taken: routine around that place, line, column. An exported routine has no such place. }
  SQL_CALLBACKS =
    'SELECT s.id, COALESCE(r.enclosing_symbol_id, 0), r.start_line, r.start_col FROM symbols s ' +
    'JOIN call_edges e ON e.target_symbol_id = s.id AND e.edge_kind = ''address'' JOIN refs r ON r.id = e.ref_id ' +
    'WHERE s.impl_start_line > 0 AND (s.directives LIKE ''%stdcall%'' OR s.directives LIKE ''%cdecl%'') ' +
    'UNION ALL SELECT s.id, 0, 0, 0 FROM symbols s WHERE s.impl_start_line > 0 AND s.directives LIKE ''%export%'' ' +
    'AND (s.directives LIKE ''%stdcall%'' OR s.directives LIKE ''%cdecl%'') ORDER BY 1, 3, 4';
  MSG = 'Code outside Delphi calls %s, and %s lets the exception %s of line %d out%s: the caller cannot unwind it. ' +
    'Put the whole body of %0:s in try..except and return an error value';
  MSG_VIA = ' (through %s)';

type
  { One routine of the search and the call that led to it. }
  TStep = record
    Routine: TPathRoutine;
    From: Integer;
    CallName: string;
  end;

  TCallbackRun = class
  strict private
    FPaths: TCallPaths;
    function StaysInProject(ARoutineId: Int64; ALine, ACol: Integer): Boolean;
    function RaiseIn(ARoutine: TPathRoutine; out AName: string; out ALine: Integer): Boolean;
    function Search(ACallback: TPathRoutine; out AFinding: TLintFinding): Boolean;
  public
    constructor Create(APaths: TCallPaths);
    function Run: TArray<TLintFinding>;
  end;

constructor TCallbackRun.Create(APaths: TCallPaths);
begin
  inherited Create;
  FPaths:= APaths;
end;

{ The routine around ABody declares AName in its var section. }
function DeclaresLocal(const ASource: TBytes; const ABody: TTSNode; const AName: string): Boolean;
begin
  Result:= False;
  var LNames: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    for var LPart: TTSNode in V210Children(ABody.Parent) do
      if LPart.NodeType = N_VARS then V210Collect(LPart, V210_IDENT, LNames);
    for var LName: TTSNode in LNames do Result:= Result or SameText(CmpText(ASource, LName), AName);
  finally
    LNames.Free;
  end;
end;

{ The address goes to a Delphi routine of the project, or into a variable outside the routine: who calls it from there is not known. A field
  of a record (WndClass.lpfnWndProc := @WndProc), a local variable and an argument of a library routine count as given to foreign code. }
function TCallbackRun.StaysInProject(ARoutineId: Int64; ALine, ACol: Integer): Boolean;
var
  LRoutine: TPathRoutine;
begin
  if ALine = NO_PLACE then Exit(False);  // exported
  if not FPaths.Find(ARoutineId, LRoutine) then Exit(True);
  var LNode: TTSNode:= FPaths.NodeAt(LRoutine, ALine, ACol);
  while not (LNode.IsNull or MatchStr(LNode.NodeType, [N_ARGS, V210_ASSIGN])) do LNode:= LNode.Parent;
  if LNode.IsNull then Exit(True);
  if LNode.NodeType = V210_ASSIGN then
  begin
    var LTaker: TTSNode:= V210Unwrap(LNode.ChildByField(V210_F_LHS));
    var LText: TBytes:= FPaths.SourceOf(LRoutine);
    Exit((LTaker.NodeType <> V210_DOT) and not DeclaresLocal(LText, FPaths.Body(LRoutine), CmpText(LText, LTaker)));
  end;
  var LCallee: TTSNode:= V210Leaf(LNode.Parent);
  for var LCall: TPathNode in FPaths.NodesOf(LRoutine) do
    if V210Same(LCall.Node, LCallee) then Exit(LRoutine.Calls[LCall.Call].TargetId <> 0);
  Result:= False;
end;

{ The first raise of the routine that nothing in it catches. A raise without a class re-raises what an except block has caught. }
function TCallbackRun.RaiseIn(ARoutine: TPathRoutine; out AName: string; out ALine: Integer): Boolean;
begin
  AName:= '';
  ALine:= 0;
  var LBody: TTSNode:= FPaths.Body(ARoutine);
  if LBody.IsNull then Exit(False);
  var LRaises: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(LBody, N_RAISE, LRaises);
    for var LRaise: TTSNode in LRaises do
    begin
      var LWhat: TArray<TTSNode>:= V210Children(LRaise);
      if (LWhat = nil) or StandsInTryExcept(LRaise, LBody) or StandsInAnonymousMethod(LRaise, LBody) or FPaths.IsDead(ARoutine, LRaise) then Continue;
      var LClass: TTSNode:= if LWhat[0].NodeType = V210_CALL then LWhat[0].ChildByField(V210_F_ENTITY) else LWhat[0];
      if LClass.NodeType = V210_DOT then LClass:= LClass.ChildByField(V210_F_LHS);
      AName:= CmpText(FPaths.SourceOf(ARoutine), LClass);
      ALine:= Integer(LRaise.StartPoint.Row) + 1;
      Exit(True);
    end;
    Result:= False;
  finally
    LRaises.Free;
  end;
end;

{ Breadth first: the shortest way is the one that is easiest to follow. }
function TCallbackRun.Search(ACallback: TPathRoutine; out AFinding: TLintFinding): Boolean;
var
  LSteps: TList<TStep>;
  LName: string;
  LLine: Integer;

  function DepthOf(AAt: Integer): Integer;
  begin
    Result:= 0;
    while LSteps[AAt].From <> NO_STEP do
    begin
      Inc(Result);
      AAt:= LSteps[AAt].From;
    end;
  end;

  function WayTo(AAt: Integer): string;
  begin
    Result:= '';
    while LSteps[AAt].From <> NO_STEP do
    begin
      Result:= LSteps[AAt].CallName + (if Result = '' then '' else ' > ') + Result;
      AAt:= LSteps[AAt].From;
    end;
  end;

  procedure AddCallees(AAt: Integer);
  var
    LStep: TStep;
  begin
    var LRoutine: TPathRoutine:= LSteps[AAt].Routine;
    var LBody: TTSNode:= FPaths.Body(LRoutine);
    for var LNode: TPathNode in FPaths.NodesOf(LRoutine) do
    begin
      if LNode.InLambda or StandsInTryExcept(LNode.Node, LBody) or not FPaths.Find(LRoutine.Calls[LNode.Call].TargetId, LStep.Routine) then Continue;
      LStep.From:= AAt;
      LStep.CallName:= LRoutine.Calls[LNode.Call].Name;
      var LKnown: Boolean:= False;
      for var LOther: TStep in LSteps do LKnown:= LKnown or (LOther.Routine = LStep.Routine);
      if not LKnown then LSteps.Add(LStep);
    end;
  end;

begin
  Result:= False;
  AFinding:= Default(TLintFinding);
  LSteps:= TList<TStep>.Create;
  try
    var LStart: TStep;
    LStart.Routine:= ACallback;
    LStart.From:= NO_STEP;
    LStart.CallName:= '';
    LSteps.Add(LStart);
    var LAt: Integer:= 0;
    while LAt < LSteps.Count do
    begin
      if RaiseIn(LSteps[LAt].Routine, LName, LLine) then
      begin
        var LWay: string:= WayTo(LAt);
        AFinding.RuleId:= RULE_NATIVE_CALLBACK;
        AFinding.Severity:= V210_WARNING;
        AFinding.FilePath:= ACallback.Path;
        AFinding.StartLine:= ACallback.Line;
        AFinding.EndLine:= ACallback.Line;
        AFinding.StartCol:= 1;
        AFinding.EndCol:= 1;
        AFinding.SymbolName:= ACallback.Name;
        AFinding.Message:= Format(MSG, [ACallback.ShortName, LSteps[LAt].Routine.ShortName, LName, LLine, if LWay = '' then '' else Format(MSG_VIA, [LWay])]);
        Exit(True);
      end;
      if DepthOf(LAt) < MAX_CALLS then AddCallees(LAt);
      Inc(LAt);
    end;
  finally
    LSteps.Free;
  end;
end;

function TCallbackRun.Run: TArray<TLintFinding>;
var
  LIds: TList<Int64>;
  LRoutine: TPathRoutine;
  LFinding: TLintFinding;
begin
  Result:= nil;
  if not (FPaths.Ctx.Store as TSQLiteSymbolStore).HasCallEdgeKind then Exit;
  LIds:= TList<Int64>.Create;
  try
    PathQuery(FPaths.Ctx, SQL_CALLBACKS,
      procedure(ARow: TArray<string>)
      begin
        var LId: Int64:= StrToInt64(ARow[0]);
        if not LIds.Contains(LId) and not StaysInProject(StrToInt64(ARow[1]), StrToInt(ARow[2]), StrToInt(ARow[3])) then LIds.Add(LId);
      end);
    for var LId: Int64 in LIds do
      if FPaths.Find(LId, LRoutine) and Search(LRoutine, LFinding) then Result:= Result + [LFinding];
  finally
    LIds.Free;
  end;
end;

function CallbacksThatRaise(APaths: TCallPaths): TArray<TLintFinding>;
begin
  var LRun: TCallbackRun:= TCallbackRun.Create(APaths);
  try
    Result:= LRun.Run;
  finally
    LRun.Free;
  end;
end;

end.
