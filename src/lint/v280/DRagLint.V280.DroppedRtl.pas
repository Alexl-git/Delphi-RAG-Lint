unit DRagLint.V280.DroppedRtl;

{ `Trim(S);` and `S.Replace('a', 'b');` as statements: the RTL function returns the new value and leaves its argument alone, so the
  statement does nothing. The usual cause is a forgotten `S:= `. discarded-effect-free-result needs an index and a proven body, and its
  fix deletes the statement; here the missing assignment is the likelier repair, so this is a rule of its own without a fix. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: the result of a text, path or date function of the RTL is dropped.</summary>
  RULE_RTL_RESULT_DISCARDED = 'rtl-result-discarded';

/// <summary>Finds calls of RTL functions without side effects that stand as a statement of their own.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per statement, on the call. Silent for a function that this unit or the project index declares under the same
/// name, inside a `with`, for a helper method whose receiver is not proven to be a string, and for conversions that are called to raise
/// (StrToInt, StrToDate).</returns>
/// <remarks>Needs no index; with one, a routine of the project that has the name of the RTL function silences the call. A date function
/// (IncDay, IncHour, DateOf ..) of the project or a library is reported when every routine of that name in the index is a function that
/// takes its arguments by value and returns a TDateTime. Any other function of a library is reported when the library index proves that
/// it only returns a value (IsProvenLibraryFunction).</remarks>
function CheckDroppedRtl(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , TreeSitter
  , DRagLint.Lint.InReach
  , DRagLint.V290.LibraryProof
  ;

const
  { The first argument is the value the caller wants changed. }
  CHANGERS: array[0..38] of string = ('trim', 'trimleft', 'trimright', 'uppercase', 'lowercase', 'ansiuppercase', 'ansilowercase',
    'stringreplace', 'ansireplacestr', 'ansireplacetext', 'replacestr', 'replacetext', 'reversestring', 'stuffstring', 'dupestring',
    'quotedstr', 'ansiquotedstr', 'leftstr', 'rightstr', 'midstr', 'wraptext', 'adjustlinebreaks', 'changefileext', 'changefilepath',
    'includetrailingpathdelimiter', 'excludetrailingpathdelimiter', 'includetrailingbackslash', 'excludetrailingbackslash',
    'incyear', 'incmonth', 'incweek', 'incday', 'inchour', 'incminute', 'incsecond', 'incmillisecond', 'dateof', 'timeof', 'expandfilename');
  { The result is of another type or another value. }
  READERS: array[0..23] of string = ('inttostr', 'uinttostr', 'inttohex', 'floattostr', 'floattostrf', 'formatfloat', 'currtostr', 'datetostr',
    'timetostr', 'datetimetostr', 'formatdatetime', 'booltostr', 'extractfilename', 'extractfilepath', 'extractfiledir', 'extractfileext',
    'extractfiledrive', 'strtointdef', 'strtofloatdef', 'strtodatedef', 'comparetext', 'comparestr', 'sametext', 'stringofchar');
  { Methods of the string helper that return a new string. Insert is not here: it changes the string itself. }
  HELPERS: array[0..12] of string = ('replace', 'trim', 'trimleft', 'trimright', 'toupper', 'tolower', 'toupperinvariant',
    'tolowerinvariant', 'substring', 'padleft', 'padright', 'remove', 'quotedstring');
  { Date functions that libraries offer again under the same name. }
  DATE_CHANGERS: array[0..9] of string = ('incyear', 'incmonth', 'incweek', 'incday', 'inchour', 'incminute', 'incsecond', 'incmillisecond', 'dateof', 'timeof');
  RTL_UNITS: array[0..5] of string = ('sysutils', 'strutils', 'dateutils', 'system.sysutils', 'system.strutils', 'system.dateutils');
  N_IDENT = 'identifier';
  N_CALL = 'exprCall';
  N_DOT = 'exprDot';
  F_ENTITY = 'entity';
  F_LHS = 'lhs';
  F_RHS = 'rhs';
  F_HEADER = 'header';
  F_NAME = 'name';
  MSG_CHANGER = '%0:s returns the new value and leaves %1:s as it is: write %1:s:= %2:s';
  MSG_READER = 'The result of %s is dropped, and the call does nothing else: use the result or remove the statement';

function InsideWith(const ANode: TTSNode): Boolean;
begin
  Result:= False;
  var LParent: TTSNode:= ANode.Parent;
  while not LParent.IsNull do
  begin
    if LParent.NodeType = 'with' then Exit(True);
    LParent:= LParent.Parent;
  end;
end;

{ True when the call ACall may reach a routine with that name of this unit or of one that it uses. A method counts only for a call inside a method. }
function DeclaredHere(AUnit: TBugShapeUnit; const ACall: TTSNode; const AName: string): Boolean;
begin
  var LOuter: TTSNode:= TBugShapeUnit.OuterRoutine(ACall);
  var LInMethod: Boolean:= (not LOuter.IsNull) and ContainsStr(AUnit.Key(LOuter.ChildByField(F_HEADER).ChildByField(F_NAME)), '.');
  for var LRoutine: TTSNode in AUnit.Nodes('defProc') do
  begin
    var LKey: string:= AUnit.Key(LRoutine.ChildByField(F_HEADER).ChildByField(F_NAME));
    if (LKey = AName) or (LInMethod and EndsStr('.' + AName, LKey)) then Exit(True);
  end;
  if AUnit.Ctx.Store = nil then Exit(False);
  var LKinds: TSymbolKindFilter:= [skProcedure, skFunction];
  if LInMethod then Include(LKinds, skMethod);
  Result:= InReach(AUnit.Ctx.Store, AUnit.Ctx.FileId, AUnit.Ctx.Store.FindSymbolsByNameOfKinds(AName, LKinds)) <> nil;
end;
{ True when every routine AName the unit can see is a function that takes the date by value and returns a date: whichever the call
  reaches, it leaves the variable as it is. }
function OnlyReturnsDate(AUnit: TBugShapeUnit; const AName: string): Boolean;
begin
  if not MatchStr(AName, DATE_CHANGERS) or (AUnit.Ctx.Store = nil) then Exit(False);
  var LRoutines: TArray<TSymbol>:= InReach(AUnit.Ctx.Store, AUnit.Ctx.FileId,
    AUnit.Ctx.Store.FindSymbolsByNameOfKinds(AName, [skProcedure, skFunction, skMethod]));
  for var LRoutine: TSymbol in LRoutines do
  begin
    var LSignature: string:= LowerCase(LRoutine.Signature);
    if (LRoutine.Kind <> skFunction) or not EndsStr(': tdatetime', LSignature) or ContainsStr(LSignature, 'var ') or ContainsStr(LSignature, 'out ') then Exit(False);
  end;
  Result:= LRoutines <> nil;
end;
{ The name of the RTL function a call reaches, lower case; '' for every other call. A date function of a library counts too. }
function RtlName(AUnit: TBugShapeUnit; const ACall: TTSNode): string;
begin
  Result:= '';
  var LEntity: TTSNode:= ACall.ChildByField(F_ENTITY);
  if LEntity.IsNull then Exit;
  if LEntity.NodeType = N_IDENT then Result:= AUnit.Key(LEntity)
  else if (LEntity.NodeType = N_DOT) and MatchStr(AUnit.Key(LEntity.ChildByField(F_LHS)), RTL_UNITS) and not AUnit.IsLocalName(LEntity.ChildByField(F_LHS)) then
    Exit(AUnit.Key(LEntity.ChildByField(F_RHS)))  // the unit is named: a routine of the project cannot be meant
  else if (LEntity.NodeType = N_DOT) and not AUnit.IsLocalName(LEntity.ChildByField(F_LHS)) and OnlyReturnsDate(AUnit, AUnit.Key(LEntity.ChildByField(F_RHS))) then
    Exit(AUnit.Key(LEntity.ChildByField(F_RHS)));
  if (Result <> '') and (MatchStr(Result, CHANGERS) or MatchStr(Result, READERS)) and DeclaredHere(AUnit, ACall, Result)
    and not OnlyReturnsDate(AUnit, Result) then Result:= '';
end;

{ The type of the first parameter when the function also returns it: the caller probably wants the variable changed. }
function ReturnsFirstType(const ASignature: string): Boolean;
begin
  var LMatch: TMatch:= TRegEx.Match(ASignature, '(?i)^\s*\((?:const\s+)?\w+[^:;)]*:\s*([\w.]+)[^)]*\)\s*:\s*([\w.]+)\s*$');
  Result:= LMatch.Success and SameText(LMatch.Groups[1].Value, LMatch.Groups[2].Value);
end;

function ChangerText(AUnit: TBugShapeUnit; const AName, ATarget, ACall: TTSNode): string;
begin
  Result:= Format(MSG_CHANGER, [AUnit.Text(AName), AUnit.Text(ATarget), AUnit.Text(ACall)]);
end;

{ The message for the statement whose only expression is AExpr; '' when it is not one of the functions. }
function MessageFor(AUnit: TBugShapeUnit; const AExpr: TTSNode): string;
begin
  Result:= '';
  if (AExpr.NodeType = N_CALL) and (TBugShapeUnit.ArgCount(AExpr) > 0) then
  begin
    var LName: string:= RtlName(AUnit, AExpr);
    var LTarget: TTSNode:= TBugShapeUnit.Arg(AExpr, 0);
    if MatchStr(LName, CHANGERS) and MatchStr(LTarget.NodeType, [N_IDENT, N_DOT]) then Exit(ChangerText(AUnit, AExpr.ChildByField(F_ENTITY), LTarget, AExpr));
    if MatchStr(LName, CHANGERS) or MatchStr(LName, READERS) then Exit(Format(MSG_READER, [AUnit.Text(AExpr.ChildByField(F_ENTITY))]));
    var LFunction: TSymbol;
    if IsProvenLibraryFunction(AUnit, AExpr, LFunction) then
      Exit(if ReturnsFirstType(LFunction.Signature) and MatchStr(LTarget.NodeType, [N_IDENT, N_DOT]) then ChangerText(AUnit, AExpr.ChildByField(F_ENTITY), LTarget, AExpr)
        else Format(MSG_READER, [AUnit.Text(AExpr.ChildByField(F_ENTITY))]));
  end;
  var LDot: TTSNode:= if AExpr.NodeType = N_CALL then AExpr.ChildByField(F_ENTITY) else AExpr;
  if LDot.IsNull or (LDot.NodeType <> N_DOT) or not MatchStr(AUnit.Key(LDot.ChildByField(F_RHS)), HELPERS) then Exit;
  var LReceiver: TTSNode:= LDot.ChildByField(F_LHS);
  if MatchStr(LReceiver.NodeType, [N_IDENT, N_DOT]) and AUnit.IsString(LReceiver) then
    Result:= ChangerText(AUnit, LDot.ChildByField(F_RHS), LReceiver, AExpr);
end;

function CheckDroppedRtl(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  for var LStatement: TTSNode in AUnit.Nodes('statement') do
  begin
    if LStatement.NamedChildCount <> 1 then Continue;
    var LExpr: TTSNode:= LStatement.NamedChild(0);
    if not MatchStr(LExpr.NodeType, [N_CALL, N_DOT]) then Continue;
    var LMessage: string:= MessageFor(AUnit, LExpr);
    if (LMessage <> '') and not InsideWith(LStatement) then Result:= Result + [AUnit.Finding(RULE_RTL_RESULT_DISCARDED, LExpr, LMessage)];
  end;
end;

end.
