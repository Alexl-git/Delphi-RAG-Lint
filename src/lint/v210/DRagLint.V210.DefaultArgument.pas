unit DRagLint.V210.DefaultArgument;

{ Rule argument-equals-default. The last arguments of a call repeat the default values of their parameters. }

interface

uses
  DRagLint.V210.BugShape.Support
  , DRagLint.V210.Modern.Support // dl:unit DRagLint.V210.Modern.Support accepted -- the shared category / severity consts of this rule family are declared once there
  ;

const
  /// <summary>Rule id: an argument that repeats the default value of its parameter.</summary>
  RULE_ARGUMENT_EQUALS_DEFAULT = 'argument-equals-default';

/// <summary>Finds trailing call arguments that are written exactly like the default value of their parameter.</summary>
/// <param name="AUnit">The parsed unit; needs an index.</param>
/// <returns>One hit per call, spanning the arguments that can go. Fixable when all of them are literals. Silent without an
/// index, when the call does not bind to one routine, and for an overloaded routine: with fewer arguments another overload
/// could be chosen. Silent as well for a row of a table: three or more calls written the same way that follow each other as
/// statements or as elements of one list, where the argument is a column.</returns>
function CheckDefaultArgument(AUnit: TBugShapeUnit): TArray<TModernHit>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

const
  LITERALS: array[0..4] of string = ('literalNumber', 'literalString', 'kTrue', 'kFalse', 'kNil');
  ARGUMENT_KINDS: array[0..7] of string = ('literalNumber', 'literalString', 'kTrue', 'kFalse', 'kNil', 'identifier', 'exprUnary', 'exprBrackets');
  ROW_LISTS: array[0..3] of string = ('block', 'statements', 'exprBrackets', 'arrInitializer');
  MIN_ROWS = 3;
  QUOTE = '''';
  MSG_ONE = '%s is what %s uses when the argument is left out';
  MSG_MANY = '%s are what %s uses when the arguments are left out';

type
  { Splits a routine signature `(A, B: T; C: U = V)` into the default value of every parameter. }
  TSignatureReader = record
  strict private
    FNames  : Integer;    { names of the current group: `A, B: T` has two }
    FValue  : string;
    FInType : Boolean;
    FInValue: Boolean;
    FResult : TArray<string>;
    procedure EndGroup;
    procedure AddToValue(AChar: Char);
    procedure AddAtTop(AChar: Char);
  public
    function Defaults(const ASignature: string): TArray<string>;
  end;

procedure TSignatureReader.EndGroup;
begin
  for var I: Integer:= 1 to FNames do FResult:= FResult + [FValue.Trim];
  FNames:= 1;
  FValue:= '';
  FInType:= False;
  FInValue:= False;
end;

procedure TSignatureReader.AddToValue(AChar: Char);
begin
  if FInValue then FValue:= FValue + AChar;
end;

{ One character outside every bracket and quote. }
procedure TSignatureReader.AddAtTop(AChar: Char);
begin
  if AChar = ';' then EndGroup
  else if FInValue then AddToValue(AChar)
  else if AChar = '=' then FInValue:= True
  else if AChar = ':' then FInType:= True
  else if (AChar = ',') and not FInType then Inc(FNames);
end;

{ '' stands for a parameter without a default. }
function TSignatureReader.Defaults(const ASignature: string): TArray<string>;
begin
  FResult:= nil;
  if not StartsStr('(', ASignature) then Exit(nil);
  FNames:= 0;
  EndGroup;
  var LDepth: Integer:= 0;
  var LQuoted: Boolean:= False;
  for var I: Integer:= 2 to Length(ASignature) do
  begin
    var LChar: Char:= ASignature[I];
    if LChar = QUOTE then LQuoted:= not LQuoted;
    if not LQuoted and CharInSet(LChar, ['(', '[', '<']) then Inc(LDepth)
    else if not LQuoted and CharInSet(LChar, [')', ']', '>']) then Dec(LDepth);
    if LDepth < 0 then Break;
    if LQuoted or (LDepth > 0) or (LChar = QUOTE) then AddToValue(LChar)
    else AddAtTop(LChar);
  end;
  EndGroup;
  Result:= FResult;
end;

{ The one routine the call binds to; Id = 0 when the index does not know it. }
function CalledRoutine(AUnit: TBugShapeUnit; const ACall: TTSNode): TSymbol;
begin
  Result:= Default(TSymbol);
  var LName: TTSNode:= ACall.ChildByField('entity');
  if LName.IsNull then Exit;
  if LName.NodeType = 'exprDot' then LName:= LName.ChildByField('rhs')
  else if (LName.NodeType = 'inherited') and (LName.NamedChildCount > 1) then LName:= LName.NamedChild(1);
  if not TModern.IsName(LName) or TModern.InWith(ACall) then Exit;
  var LStore: ISymbolStore:= AUnit.Ctx.Store;
  var LRef: TReference:= LStore.FindReferenceAt(AUnit.Ctx.FileId, Integer(LName.StartPoint.Row) + 1, Integer(LName.StartPoint.Column) + 1);
  if not SameText(LRef.NameText, AUnit.Text(LName)) then Exit;
  if LRef.SymbolId > 0 then Exit(LStore.GetSymbolById(LRef.SymbolId));
  if (LRef.ExternalTarget = '') or (LRef.ExternalKind <> '') or (AUnit.Ctx.LibStore = nil) then Exit;
  var LFound: TArray<TSymbol>:= AUnit.Ctx.LibStore.FindSymbolsByQualifiedName(LRef.ExternalTarget);
  if Length(LFound) = 1 then Result:= LFound[0];
end;

{ True when the call is one of at least MIN_ROWS neighbours that are the same text up to the name of the routine:
  statements (`Add(Rule(..));` below each other) or elements of one bracket list / array constant. }
function IsTableRow(AUnit: TBugShapeUnit; const ACall: TTSNode): Boolean;
begin
  Result:= False;
  var LItem: TTSNode:= ACall;
  while (not LItem.Parent.IsNull) and not MatchStr(LItem.Parent.NodeType, ROW_LISTS) do
  begin
    LItem:= LItem.Parent;
    if LItem.NodeType = 'defProc' then Exit;
  end;
  if LItem.Parent.IsNull then Exit;
  var LText: string:= AUnit.Text(LItem);
  var LHead: string:= Copy(LText, 1, AUnit.Text(LItem).IndexOf(AUnit.Text(ACall))) + AUnit.Text(ACall.ChildByField('entity'));
  LHead:= LHead.ToLower.Replace(' ', '') + '(';
  var LRows: Integer:= 0;
  var LSeen: Boolean:= False;
  for var I: Integer:= 0 to LItem.Parent.NamedChildCount - 1 do
  begin
    var LNext: TTSNode:= LItem.Parent.NamedChild(I);
    if LNext.NodeType = 'comment' then Continue;
    if AUnit.Key(LNext).StartsWith(LHead) then Inc(LRows)
    else if LSeen then Break
    else LRows:= 0;
    LSeen:= LSeen or (LNext.StartByte = LItem.StartByte);
  end;
  Result:= LRows >= MIN_ROWS;
end;

{ Position of the first trailing argument that repeats its default; the argument count when there is none. }
function FirstRepeated(AUnit: TBugShapeUnit; const ACall: TTSNode; const ADefaults: TArray<string>; out AAllLiteral: Boolean): Integer;
begin
  Result:= TBugShapeUnit.ArgCount(ACall);
  AAllLiteral:= True;
  while (Result > 0) and (ADefaults[Result - 1] <> '') do
  begin
    var LArg: TTSNode:= TBugShapeUnit.Arg(ACall, Result - 1);
    var LDefault: string:= ADefaults[Result - 1];
    { a string keeps its case; every other value compares like an identifier }
    var LSame: Boolean:= if LArg.NodeType = 'literalString' then AUnit.Text(LArg) = LDefault
      else AUnit.Key(LArg) = LDefault.ToLower.Replace(' ', '');
    if not LSame then Break;
    AAllLiteral:= AAllLiteral and MatchStr(LArg.NodeType, LITERALS);
    Dec(Result);
  end;
end;

{ The hit of one call whose arguments from AFirst on can go. }
function HitOf(AUnit: TBugShapeUnit; const ACall: TTSNode; AFirst: Integer; const ARoutine: string; AFixable: Boolean): TModernHit;
begin
  var LCount: Integer:= TBugShapeUnit.ArgCount(ACall);
  var LFrom: TTSNode:= TBugShapeUnit.Arg(ACall, AFirst);
  var LLast: TTSNode:= TBugShapeUnit.Arg(ACall, LCount - 1);
  var LTexts: TArray<string>:= nil;
  for var I: Integer:= AFirst to LCount - 1 do LTexts:= LTexts + [AUnit.Text(TBugShapeUnit.Arg(ACall, I))];
  Result:= TModern.Hit(AUnit, RULE_ARGUMENT_EQUALS_DEFAULT, MODERN_SEVERITY, LFrom,
    Format(if LCount - AFirst = 1 then MSG_ONE else MSG_MANY, [string.Join(', ', LTexts), ARoutine]));
  if not AFixable then Exit;
  TModern.Replace(Result, ACall, '');
  Result.FromByte:= LFrom.StartByte;
  Result.FromPoint:= LFrom.StartPoint;
  if AFirst > 0 then
  begin
    var LBefore: TTSNode:= TBugShapeUnit.Arg(ACall, AFirst - 1);   { the comma goes as well }
    Result.FromByte:= LBefore.EndByte;
    Result.FromPoint:= LBefore.EndPoint;
  end;
  Result.ToByte:= LLast.EndByte;
  Result.ToPoint:= LLast.EndPoint;
end;

function CheckDefaultArgument(AUnit: TBugShapeUnit): TArray<TModernHit>;
var
  LReader : TSignatureReader;
  LLiteral: Boolean;
begin
  Result:= nil;
  if (AUnit.Ctx.Store = nil) or (AUnit.Ctx.FileId = 0) then Exit;
  for var LCall: TTSNode in AUnit.Nodes('exprCall') do
  begin
    var LCount: Integer:= TBugShapeUnit.ArgCount(LCall);
    if (LCount = 0) or not MatchStr(TBugShapeUnit.Arg(LCall, LCount - 1).NodeType, ARGUMENT_KINDS) then Continue;
    var LRoutine: TSymbol:= CalledRoutine(AUnit, LCall);
    if (LRoutine.Id = 0) or (LRoutine.Kind not in [skProcedure, skFunction, skMethod, skConstructor])
        or not LRoutine.Signature.Contains('=') or LRoutine.Directives.ToLower.Contains('overload') then Continue;
    var LDefaults: TArray<string>:= LReader.Defaults(LRoutine.Signature);
    if LCount > Length(LDefaults) then Continue;
    var LFirst: Integer:= FirstRepeated(AUnit, LCall, LDefaults, LLiteral);
    if (LFirst < LCount) and not IsTableRow(AUnit, LCall) then Result:= Result + [HitOf(AUnit, LCall, LFirst, LRoutine.Name, LLiteral)];
  end;
end;

end.
