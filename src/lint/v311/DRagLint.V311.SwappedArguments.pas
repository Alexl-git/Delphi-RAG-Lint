unit DRagLint.V311.SwappedArguments;

{ arguments-in-swapped-order: two arguments carry the names of each other's parameters. `CreateMap(OwnsKeys, OwnsValues)` for a routine that takes
  (AOwnsValues, AOwnsKeys: Boolean) compiles, because both are Boolean, and does the opposite of what it says.

  PROOF. The index is certain which routine is called, both parameters have the same type, and each argument is a plain name that equals the name of the
  other's parameter; a leading A, P, L or F does not count.

  SILENT for names that are only an order (A and B, Item1 and Item2, First and Second, Left and Right), because a comparison is turned round on purpose;
  for Width and Height (a quarter turn); inside a routine that also calls the same routine the straight way; and when the routine calls itself. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V311.ClassMembers
  ;

const
  /// <summary>Rule id: two arguments stand in each other's place.</summary>
  RULE_SWAPPED_ARGUMENTS = 'arguments-in-swapped-order';

/// <summary>Finds calls whose argument names match the parameters crosswise.</summary>
/// <param name="AMembers">Parameters of the project's routines.</param>
/// <returns>One finding per call.</returns>
function ArgumentsInSwappedOrder(AMembers: TClassMembers): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  , DRagLint.V270.CallPaths
  , DRagLint.Query.Flow.Scope
  ;

const
  NAME_MIN = 3;       { shorter names say nothing }
  HEADS = ['a', 'p', 'l', 'f'];
  { pairs that name an order or a direction somebody may turn round on purpose }
  ORDER_WORDS: array[0..15] of string = ('first', 'second', 'left', 'right', 'width', 'height', 'top', 'bottom', 'old', 'new', 'from', 'to', 'low', 'high', 'row', 'col');
  MSG = '%s gets %s where it expects %s, and %s where it expects %s: the two arguments have changed places. Put them in the order of the declaration';

type
  TNamedValue = record
    Shown: string;
    Key: string;
    TypeName: string;
  end;

{ The name without prefix and case; '' when it says nothing. }
function KeyOf(const AName: string): string;
begin
  Result:= AName.Substring(AName.LastIndexOf('.') + 1);
  if (Length(Result) > NAME_MIN) and CharInSet(Result.ToLower.Chars[0], HEADS) and CharInSet(Result.Chars[1], ['A'..'Z']) then Result:= Result.Substring(1);
  Result:= LowerCase(Result);
  if (Length(Result) < NAME_MIN) or CharInSet(Result.Chars[Length(Result) - 1], ['0'..'9']) or MatchStr(Result, ORDER_WORDS) then Result:= '';
end;

function ParamsAsValues(const AParams: TArray<string>): TArray<TNamedValue>;
begin
  SetLength(Result, Length(AParams));
  for var I: Integer:= 0 to High(AParams) do
  begin
    var LColon: Integer:= AParams[I].IndexOf(':');
    Result[I].Shown:= AParams[I].Substring(0, LColon);
    Result[I].Key:= KeyOf(Result[I].Shown);
    Result[I].TypeName:= LowerCase(AParams[I].Substring(LColon + 1).Trim);
  end;
end;

{ I and J of the first two arguments that name each other's parameter; False when there are none. }
function FindSwap(AScope: TFlowScope; ARoutine: TPathRoutine; const AArgs: TArray<TTSNode>; const AParams: TArray<TNamedValue>; out AFirst, ASecond: Integer): Boolean;
begin
  AFirst:= 0;
  ASecond:= 0;
  var LKeys: TArray<string>:= nil;
  SetLength(LKeys, Length(AArgs));
  for var I: Integer:= 0 to High(AArgs) do
    if MatchStr(AArgs[I].NodeType, [V210_IDENT, V210_DOT]) then LKeys[I]:= KeyOf(AScope.Text(ARoutine, AArgs[I]));
  for var I: Integer:= 0 to High(LKeys) do
    for var K: Integer:= I + 1 to High(LKeys) do
    begin
      var LCrosswise: Boolean:= (LKeys[I] = AParams[K].Key) and (LKeys[K] = AParams[I].Key);
      if LCrosswise and (LKeys[I] <> '') and (LKeys[K] <> '') and (LKeys[I] <> LKeys[K]) and (AParams[I].TypeName = AParams[K].TypeName) then
      begin
        AFirst:= I;
        ASecond:= K;
        Exit(True);
      end;
    end;
  Result:= False;
end;

{ The routine calls the target a second time with the two names in the order of the declaration. }
function HasStraightCall(AScope: TFlowScope; ARoutine: TPathRoutine; ATarget: Int64; const AParams: TArray<TNamedValue>; AFirst, ASecond: Integer): Boolean;
begin
  Result:= False;
  for var LNode: TPathNode in AScope.Paths.NodesOf(ARoutine) do
  begin
    if ARoutine.Calls[LNode.Call].TargetId <> ATarget then Continue;
    var LArgs: TArray<TTSNode>:= PathArgsOf(LNode.Node);
    if (Length(LArgs) > ASecond) and (KeyOf(AScope.Text(ARoutine, LArgs[AFirst])) = AParams[AFirst].Key) and
      (KeyOf(AScope.Text(ARoutine, LArgs[ASecond])) = AParams[ASecond].Key) then Exit(True);
  end;
end;

function ArgumentsInSwappedOrder(AMembers: TClassMembers): TArray<TLintFinding>;
var
  LFirst, LSecond: Integer;
begin
  Result:= nil;
  var LScope: TFlowScope:= AMembers.Scope;
  for var LRoutine: TPathRoutine in LScope.Paths.Routines do
  begin
    { most routines have no call with two parameters that could be meant }
    var LMayFit: Boolean:= False;
    for var LCall: TPathCall in LRoutine.Calls do
      LMayFit:= LMayFit or ((LCall.TargetId <> 0) and not LCall.IsProperty and (Length(AMembers.ParamsOf(LCall.TargetId)) > 1));
    if not LMayFit then Continue;
    for var LNode: TPathNode in LScope.Paths.NodesOf(LRoutine) do
    begin
      var LCall: TPathCall:= LRoutine.Calls[LNode.Call];
      if (LCall.TargetId = 0) or LCall.IsProperty or (LCall.TargetId = LRoutine.Id) then Continue;
      var LParams: TArray<TNamedValue>:= ParamsAsValues(AMembers.ParamsOf(LCall.TargetId));
      var LArgs: TArray<TTSNode>:= PathArgsOf(LNode.Node);
      if (Length(LArgs) < 2) or (Length(LArgs) > Length(LParams)) then Continue;
      if not FindSwap(LScope, LRoutine, LArgs, LParams, LFirst, LSecond) or HasStraightCall(LScope, LRoutine, LCall.TargetId, LParams, LFirst, LSecond) then Continue;
      var LAt: TMemberUse:= Default(TMemberUse);
      LAt.Path:= LRoutine.Path;
      LAt.Line:= LCall.Line;
      LAt.Col:= LCall.Col;
      Result:= Result + [AMembers.Finding(RULE_SWAPPED_ARGUMENTS, V210_WARNING, LAt, LCall.Name, LRoutine.Name,
        Format(MSG, [LCall.Shown, LScope.Text(LRoutine, LArgs[LFirst]), LParams[LFirst].Shown, LScope.Text(LRoutine, LArgs[LSecond]), LParams[LSecond].Shown]))];
    end;
  end;
end;

end.
