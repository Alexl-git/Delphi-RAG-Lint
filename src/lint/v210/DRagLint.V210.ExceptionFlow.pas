unit DRagLint.V210.ExceptionFlow;

{ Rule exception-as-loop-control. Raising and catching an exception costs far more than a test, stops the debugger on
  every pass and hides real errors behind the expected one. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  , DRagLint.V210.RecordFacts
  ;

const
  /// <summary>Rule id: an exception steers a loop.</summary>
  RULE_EXCEPTION_LOOP = 'exception-as-loop-control';

/// <summary>Finds, inside a loop, a raise that the same routine catches in the same pass, and a conversion whose failure an
/// except block replaces by a default although a Try function exists.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <param name="ATypes">Not used.</param>
/// <returns>One finding per raise and one per conversion. Silent when the handler raises again, calls something or reads the exception, when only handlers of other
/// classes follow, and outside loops.</returns>
function CheckExceptionFlow(AUnit: TBugShapeUnit; ATypes: TTypeFactReader): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  , DRagLint.V151.CMP.Support
  ;

const
  MSG_RAISE = 'This raise is caught %d line(s) below, in the same pass of the loop: an exception used as a jump. ' +
    'Use Continue, Break or an if';
  MSG_CONVERT = '%s in a loop raises for every bad value only to be caught here. Use Try%s, which returns False instead';
  LOOPS: array[0..3] of string = ('for', 'foreach', 'while', 'repeat');
  ROUTINES: array[0..1] of string = ('defProc', 'lambda');
  CONVERSIONS: array[0..12] of string = ('strtoint', 'strtoint64', 'strtouint', 'strtouint64', 'strtofloat', 'strtocurr',
    'strtobool', 'strtodate', 'strtotime', 'strtodatetime', 'encodedate', 'encodetime', 'encodedatetime');
  N_IDENT = 'identifier';
  N_TRY = 'try';
  N_CALL = 'exprCall';
  N_HANDLER = 'exceptionHandler';
  N_ELSE = 'exceptionElse';
  N_STATEMENTS = 'statements';
  N_RAISE = 'raise';

function InLoop(const ANode: TTSNode): Boolean;
begin
  var LNode: TTSNode:= ANode.Parent;
  while (not LNode.IsNull) and not MatchStr(LNode.NodeType, ROUTINES) do
  begin
    if MatchStr(LNode.NodeType, LOOPS) then Exit(True);
    LNode:= LNode.Parent;
  end;
  Result:= False;
end;

{ The children of a try..except that stand behind `except`; nil for try..finally. }
function ExceptPart(const ATry: TTSNode): TArray<TTSNode>;
begin
  Result:= nil;
  var LBehind: Boolean:= False;
  for var I: Integer:= 0 to ATry.NamedChildCount - 1 do
  begin
    var LKind: string:= ATry.NamedChild(I).NodeType;
    if LKind = 'kExcept' then LBehind:= True
    else if LBehind and MatchStr(LKind, [N_HANDLER, N_ELSE, N_STATEMENTS]) then Result:= Result + [ATry.NamedChild(I)];
  end;
end;

{ The statements between `try` and `except`; a null node for an empty part. }
function TryPart(const ATry: TTSNode): TTSNode;
begin
  Result:= if ATry.NamedChildCount > 1 then ATry.NamedChild(1) else Default(TTSNode);
  if (not Result.IsNull) and (Result.NodeType <> N_STATEMENTS) then Result:= Default(TTSNode);
end;

{ Class a handler names; '' for `except` without `on`, and for `else`. }
function HandledClass(AUnit: TBugShapeUnit; const AHandler: TTSNode): string;
begin
  Result:= '';
  if AHandler.NodeType <> N_HANDLER then Exit;
  for var I: Integer:= 0 to AHandler.NamedChildCount - 1 do
    if AHandler.NamedChild(I).NodeType = 'typeref' then Exit(CmpLeaf(AUnit.Key(AHandler.NamedChild(I))));
end;

{ The part of the except block that takes an exception of class AClass; null when none surely does. }
function TakenBy(AUnit: TBugShapeUnit; const AParts: TArray<TTSNode>; const AClass: string): TTSNode;
begin
  for var LPart: TTSNode in AParts do
    if MatchStr(HandledClass(AUnit, LPart), ['', 'exception', AClass]) then Exit(LPart);
  Result:= Default(TTSNode);
end;

{ The innermost try..except whose try part holds ANode, within the same routine and the same pass of the loop. }
function EnclosingExcept(const ANode: TTSNode): TTSNode;
begin
  var LChild: TTSNode:= ANode;
  Result:= ANode.Parent;
  while not Result.IsNull do
  begin
    if MatchStr(Result.NodeType, ROUTINES) or MatchStr(Result.NodeType, LOOPS) then Exit(Default(TTSNode));
    if (Result.NodeType = N_TRY) and (ExceptPart(Result) <> nil) then
    begin
      var LBody: TTSNode:= TryPart(Result);
      if LBody.IsNull or (LBody.StartByte <> LChild.StartByte) then Result:= Default(TTSNode);
      Exit;
    end;
    LChild:= Result;
    Result:= Result.Parent;
  end;
end;

{ Class of `raise TFoo.Create(..)`; '' for any other raise. }
function RaisedClass(AUnit: TBugShapeUnit; const ARaise: TTSNode): string;
begin
  Result:= '';
  if ARaise.NamedChildCount <= 1 then Exit;
  var LExpr: TTSNode:= ARaise.NamedChild(1);
  if LExpr.NodeType = N_CALL then LExpr:= LExpr.ChildByField('entity');
  if LExpr.NodeType = 'exprDot' then Result:= CmpLeaf(AUnit.Key(LExpr.ChildByField('lhs')));
end;

{ True when an except part neither raises nor calls anything but Free: a handler that calls may log or show the error. }
function OnlySteers(AUnit: TBugShapeUnit; const APart: TTSNode): Boolean;
begin
  Result:= (NodesBelow(APart, N_RAISE) = nil) and (NodesBelow(APart, N_CALL) = nil);
  for var LStatement: TTSNode in NodesBelow(APart, 'statement') do
  begin
    var LText: string:= AUnit.Key(LStatement).TrimRight([';']);
    Result:= Result and (MatchStr(LText, ['', 'continue', 'break', 'exit']) or LText.EndsWith('.free'));
  end;
end;

{ True when a handler reads the exception it names (`on E: T do Log(E.Message)`): it reports an error, it does not steer. }
function ReadsException(AUnit: TBugShapeUnit; const AHandler: TTSNode): Boolean;
begin
  Result:= False;
  if (AHandler.NodeType <> N_HANDLER) or (AHandler.NamedChild(1).NodeType <> N_IDENT) then Exit;
  var LName: string:= AUnit.Key(AHandler.NamedChild(1));
  for var LIdent: TTSNode in NodesBelow(AHandler, N_IDENT) do
    if (LIdent.StartByte > AHandler.NamedChild(1).StartByte) and (AUnit.Key(LIdent) = LName) then Exit(True);
end;

function CheckRaise(AUnit: TBugShapeUnit; const ARaise: TTSNode): TArray<TLintFinding>;
begin
  Result:= nil;
  var LClass: string:= RaisedClass(AUnit, ARaise);
  var LTry: TTSNode:= EnclosingExcept(ARaise);
  if (LClass = '') or LTry.IsNull or not InLoop(LTry) then Exit;
  var LHandler: TTSNode:= TakenBy(AUnit, ExceptPart(LTry), LClass);
  if LHandler.IsNull or not OnlySteers(AUnit, LHandler) or ReadsException(AUnit, LHandler) then Exit;
  var LDistance: Integer:= Integer(LHandler.StartPoint.Row) - Integer(ARaise.StartPoint.Row);
  Result:= [AUnit.Finding(RULE_EXCEPTION_LOOP, ARaise, Format(MSG_RAISE, [LDistance]))];
end;

{ The try part is one assignment from one conversion, and the except block calls nothing: it sets a default or leaves. }
function CheckConversion(AUnit: TBugShapeUnit; const ATry: TTSNode): TArray<TLintFinding>;
begin
  Result:= nil;
  var LBody: TTSNode:= TryPart(ATry);
  var LParts: TArray<TTSNode>:= ExceptPart(ATry);
  if LBody.IsNull or (LParts = nil) or (LBody.NamedChildCount <> 1) or not InLoop(ATry) then Exit;
  if LBody.NamedChild(0).NodeType <> 'assignment' then Exit;
  var LCall: TTSNode:= TBugShapeUnit.Strip(LBody.NamedChild(0).ChildByField('rhs'));
  if LCall.IsNull or (LCall.NodeType <> N_CALL) then Exit;
  var LName: TTSNode:= LCall.ChildByField('entity');
  if not MatchStr(CmpLeaf(AUnit.Key(LName)), CONVERSIONS) then Exit;
  for var LPart: TTSNode in LParts do
    if not OnlySteers(AUnit, LPart) then Exit;
  Result:= [AUnit.Finding(RULE_EXCEPTION_LOOP, LCall, Format(MSG_CONVERT, [AUnit.Text(LName), CmpLeaf(AUnit.Text(LName))]))];
end;

function CheckExceptionFlow(AUnit: TBugShapeUnit; ATypes: TTypeFactReader): TArray<TLintFinding>;
begin
  Result:= nil;
  for var LRaise: TTSNode in NodesBelow(ATypes.Root, N_RAISE) do Result:= Result + CheckRaise(AUnit, LRaise);
  for var LTry: TTSNode in NodesBelow(ATypes.Root, N_TRY) do Result:= Result + CheckConversion(AUnit, LTry);
end;

end.
