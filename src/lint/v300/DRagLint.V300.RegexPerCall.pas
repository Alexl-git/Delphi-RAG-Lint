unit DRagLint.V300.RegexPerCall;

{ regex-compiled-per-call: a routine compiles a pattern that is the same in every call, and a loop calls that routine. It is the case
  regex-created-in-loop does not see, because the loop stands in another routine. The RTL keeps no compiled patterns.

  The pattern must be built from text constants written in the routine. The call in the loop must be bound to the routine with certainty. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V270.CallPaths
  ;

const
  /// <summary>Rule id: a constant pattern is compiled in a routine that a loop calls.</summary>
  RULE_REGEX_PER_CALL = 'regex-compiled-per-call';

/// <summary>Finds routines that compile a constant pattern and are called in a loop.</summary>
/// <param name="APaths">The call graph of the project.</param>
/// <returns>One finding per routine, on the first such pattern.</returns>
function RegexesCompiledPerCall(APaths: TCallPaths): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  ;

const
  CLASS_KEY = 'regularexpressions.tregex.';
  M_CREATE = 'create';
  STATIC_METHODS: array[0..4] of string = ('ismatch', 'match', 'matches', 'replace', 'split');
  LOOPS: array[0..3] of string = ('while', 'repeat', 'for', 'foreach');
  COUNTED: array[0..1] of string = ('for', 'foreach');
  LITERAL = 'literalString';
  RECEIVER = 'TRegEx';
  MSG = '%s compiles the same pattern in every call, and %s calls it in a loop (%s, line %d). Create the TRegEx once, before the loop or in ' +
    'the object, and pass it on; one TRegEx must not be used by two threads at a time';

type
  TCompile = record
    Routine: TPathRoutine;
    Call: TPathCall;
  end;

{ The text of ANode is the same in every run: literals and their sum. }
function IsConstantText(const ANode: TTSNode): Boolean;
begin
  var LNode: TTSNode:= V210Unwrap(ANode);
  if LNode.IsNull then Exit(False);
  if LNode.NodeType = V210_BINARY then
    Exit(IsConstantText(LNode.ChildByField(V210_F_LHS)) and IsConstantText(LNode.ChildByField(V210_F_RHS)));
  Result:= LNode.NodeType = LITERAL;
end;

{ ANode runs once per pass of a loop of its routine. }
function IsInLoop(const ANode: TTSNode): Boolean;
begin
  Result:= False;
  var LNode: TTSNode:= ANode;
  var LUp: TTSNode:= LNode.Parent;
  while not LUp.IsNull and not MatchStr(LUp.NodeType, [V210_ROUTINE, V210_LAMBDA]) do
  begin
    { the bounds and the list of a for loop are read once }
    if MatchStr(LUp.NodeType, LOOPS) and (not MatchStr(LUp.NodeType, COUNTED) or V210Same(LUp.ChildByField(V210_F_BODY), LNode)) then Exit(True);
    LNode:= LUp;
    LUp:= LNode.Parent;
  end;
end;

function IsCompile(const ACall: TPathCall): Boolean;
begin
  var LName: string:= LowerCase(ACall.TargetName);
  Result:= LName.Contains(CLASS_KEY) and ((ACall.Name.ToLower = M_CREATE) or MatchText(ACall.Name, STATIC_METHODS)) and
    ACall.Receiver.EndsWith(RECEIVER, True);
end;

{ The pattern of a compiling call is constant, and the call itself stands in no loop. }
function IsWanted(const ACall: TPathCall; const ANode: TTSNode): Boolean;
begin
  if not IsCompile(ACall) then Exit(False);
  var LArgs: TArray<TTSNode>:= PathArgsOf(ANode);
  var LPattern: Integer:= if SameText(ACall.Name, M_CREATE) then 0 else 1;
  Result:= (Length(LArgs) > LPattern) and IsConstantText(LArgs[LPattern]) and not IsInLoop(ANode);
end;

procedure Collect(APaths: TCallPaths; AFound: TDictionary<Int64, TCompile>);
begin
  for var LRoutine: TPathRoutine in APaths.Routines do
  begin
    var LHasRegex: Boolean:= False;
    for var LCall: TPathCall in LRoutine.Calls do LHasRegex:= LHasRegex or IsCompile(LCall);
    if not LHasRegex then Continue;
    for var LNode: TPathNode in APaths.NodesOf(LRoutine) do
      if not LNode.InLambda and IsWanted(LRoutine.Calls[LNode.Call], LNode.Node) and not AFound.ContainsKey(LRoutine.Id) then
      begin
        var LCompile: TCompile;
        LCompile.Routine:= LRoutine;
        LCompile.Call:= LRoutine.Calls[LNode.Call];
        AFound.Add(LRoutine.Id, LCompile);
      end;
  end;
end;

function FindingOf(APaths: TCallPaths; const ACompile: TCompile; ACaller: TPathRoutine; ALine: Integer): TLintFinding;
begin
  Result:= Default(TLintFinding);
  Result.RuleId:= RULE_REGEX_PER_CALL;
  Result.Severity:= APaths.Ctx.Cfg.ApplySeverity(RULE_REGEX_PER_CALL, V210_HINT);
  Result.FilePath:= ACompile.Routine.Path;
  Result.StartLine:= ACompile.Call.Line;
  Result.StartCol:= ACompile.Call.Col;
  Result.EndLine:= ACompile.Call.Line;
  Result.EndCol:= ACompile.Call.Col + Length(ACompile.Call.Name);
  Result.SymbolName:= ACompile.Routine.Name;
  Result.Message:= Format(MSG, [ACompile.Routine.ShortName, ACaller.ShortName, ExtractFileName(ACaller.Path), ALine]);
end;

function RegexesCompiledPerCall(APaths: TCallPaths): TArray<TLintFinding>;
var
  LCompile: TCompile;
begin
  Result:= nil;
  var LFound: TDictionary<Int64, TCompile>:= TDictionary<Int64, TCompile>.Create;
  try
    Collect(APaths, LFound);
    if LFound.Count = 0 then Exit;
    for var LCaller: TPathRoutine in APaths.Routines do
    begin
      var LMayCall: Boolean:= False;
      for var LCall: TPathCall in LCaller.Calls do LMayCall:= LMayCall or LFound.ContainsKey(LCall.TargetId);
      if not LMayCall then Continue;
      for var LNode: TPathNode in APaths.NodesOf(LCaller) do
      begin
        var LCall: TPathCall:= LCaller.Calls[LNode.Call];
        if not LFound.TryGetValue(LCall.TargetId, LCompile) or (LCompile.Routine = LCaller) or not IsInLoop(LNode.Node) then Continue;
        Result:= Result + [FindingOf(APaths, LCompile, LCaller, LCall.Line)];
        LFound.Remove(LCall.TargetId);
      end;
    end;
  finally
    LFound.Free;
  end;
end;

end.
