unit DRagLint.V290.NewaSameValue;

{ parameter-always-same-value: every call gives a parameter the same literal, or no call ever gives an optional parameter. The parameter
  is a choice nobody makes: the value can stand in the routine. One finding per routine, at the declaration, for all such parameters.

  SILENT for a routine
    * that DRagLint.V290.NewaCalls does not know all calls of;
    * with fewer than MIN_CALLS calls;
    * of an automated test: a helper there is written for the next case too;
    * whose call passes a constant or an expression: a name says why the value is what it is, and it can change.
  and for a parameter that is there for the shape of the call:
    * a routine beside it has a parameter of that name (ReadString and ReadInteger with a Section each);
    * a number among several parameters of one declaration: a point, a size, a range;
    * the owner of a component;
    * its name says that it is only a filler: Dummy, Reserved, Unused.
  A call of the routine from itself that hands its own parameter on does not count: it gives no value of its own. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Lint.Config
  , DRagLint.V290.NewaCalls
  ;

const
  /// <summary>Rule id: every call gives a parameter the same value.</summary>
  RULE_SAME_VALUE = 'parameter-always-same-value';
  /// <summary>Fewest calls that show a habit.</summary>
  MIN_CALLS = 3;

/// <summary>Finds parameters that get the same value in every call.</summary>
/// <param name="ACalls">The calls of the project.</param>
/// <param name="ACfg">Severity of the rule.</param>
/// <returns>One finding per routine, on its declaration.</returns>
function CheckSameValues(ACalls: TKnownCalls; const ACfg: TLintConfig): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- names of severities and categories
  ;

const
  MAX_SHOWN = 40;
  TYPE_OWNER = 'TComponent';
  FILLERS: TArray<string> = ['Dummy', 'Reserved', 'Unused'];
  NUMBER_STARTS = ['0'..'9', '-', '$'];
  MSG = 'All %d calls of %s %s: %s. Put the value into the routine and drop the parameter';
  PART_PASSED = 'pass %s for %s';
  PART_DEFAULT = 'leave out %s (default %s)';

{ With or without a prefix: Dummy, ADummy, lpReserved. }
function IsFiller(const AName: string): Boolean;
begin
  Result:= False;
  for var LFiller: string in FILLERS do
    if EndsText(LFiller, AName) then Exit(True);
end;

{ The value AIndex has in every call, as `pass 0 for ACount`; '' when the calls differ. }
function SameValueText(ARoutine: TKnownRoutine; const AParameter: TKnownParameter; AIndex: Integer): string;
begin
  Result:= '';
  if AParameter.IsByRef or SameText(AParameter.TypeName, TYPE_OWNER) or IsFiller(AParameter.Name) then Exit;
  var LCounted: Integer:= 0;
  var LPassed: Integer:= 0;
  var LValue: string:= '';
  for var LCall: TKnownCall in ARoutine.Calls do
  begin
    var LHere: string:= AParameter.Default;
    if AIndex <= High(LCall.Arguments) then
    begin
      var LArgument: TCallArgument:= LCall.Arguments[AIndex];
      if (LArgument.Kind = akName) and (LCall.CallerId = ARoutine.Id) and SameText(LArgument.Text, AParameter.Name) then Continue;
      if LArgument.Kind <> akLiteral then Exit;
      LHere:= LArgument.Text;
      Inc(LPassed);
    end;
    if (LHere = '') or (LCounted > 0) and (LHere <> LValue) then Exit;
    LValue:= LHere;
    Inc(LCounted);
  end;
  if (LCounted < MIN_CALLS) or AParameter.IsGrouped and CharInSet(LValue[1], NUMBER_STARTS) then Exit;
  if Length(LValue) > MAX_SHOWN then LValue:= Copy(LValue, 1, MAX_SHOWN) + '..';
  Result:= if LPassed = 0 then Format(PART_DEFAULT, [AParameter.Name, LValue]) else Format(PART_PASSED, [LValue, AParameter.Name]);
end;

function FindingOf(ARoutine: TKnownRoutine; const AParts: string; const ACfg: TLintConfig): TLintFinding;
begin
  Result:= Default(TLintFinding);
  Result.RuleId:= RULE_SAME_VALUE;
  Result.Severity:= ACfg.ApplySeverity(RULE_SAME_VALUE, V210_HINT);
  Result.FilePath:= ARoutine.Path;
  Result.StartLine:= ARoutine.Line;
  Result.StartCol:= ARoutine.Col;
  Result.EndLine:= ARoutine.Line;
  Result.EndCol:= ARoutine.Col + Length(ARoutine.Name);
  Result.SymbolName:= ARoutine.Name;
  Result.Message:= Format(MSG, [Length(ARoutine.Calls), ARoutine.Shown, AParts, ARoutine.PlacesText]);
end;

function PartsOf(ACalls: TKnownCalls; ARoutine: TKnownRoutine): string;
begin
  if Length(ARoutine.Calls) < MIN_CALLS then Exit('');
  var LParts: TArray<string>:= nil;
  var LParameters: TArray<TKnownParameter>:= ARoutine.Parameters;
  for var I: Integer:= 0 to High(LParameters) do
  begin
    var LPart: string:= SameValueText(ARoutine, LParameters[I], I);
    if (LPart <> '') and not ACalls.SharesParameter(ARoutine, LParameters[I].Name) and
      not ACalls.RepeatsLibraryParameter(ARoutine, LParameters[I].Name) then LParts:= LParts + [LPart];
  end;
  Result:= string.Join(' and ', LParts);
end;

function CheckSameValues(ACalls: TKnownCalls; const ACfg: TLintConfig): TArray<TLintFinding>;
begin
  Result:= nil;
  var LFound: TArray<TKnownRoutine>:= nil;
  for var LRoutine: TKnownRoutine in ACalls.Routines do
    if not LRoutine.IsOfTest and (PartsOf(ACalls, LRoutine) <> '') then LFound:= LFound + [LRoutine];
  for var LRoutine: TKnownRoutine in ACalls.WithoutOtherUsers(RULE_SAME_VALUE, LFound) do
    Result:= Result + [FindingOf(LRoutine, PartsOf(ACalls, LRoutine), ACfg)];
end;

end.