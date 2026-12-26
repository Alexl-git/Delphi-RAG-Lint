unit DRagLint.V290.NewaUnusedResult;

{ function-result-never-used: a function whose result no call looks at. Either a failure goes unseen at every place, or the function is a
  procedure. One finding at the declaration; function-result-ignored reports the single calls instead.

  SILENT for a function
    * that DRagLint.V290.NewaCalls does not know all calls of;
    * with a var or out parameter: what the caller needs comes back there;
    * that returns its own class, or the type of its first parameter: made to be chained;
    * that gives back what it added or made (AddItem), unless the result is a Boolean. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Lint.Config
  , DRagLint.V290.NewaCalls
  ;

const
  /// <summary>Rule id: no call of a function uses its result.</summary>
  RULE_UNUSED_RESULT = 'function-result-never-used';

/// <summary>Finds functions whose result nobody uses.</summary>
/// <param name="ACalls">The calls of the project.</param>
/// <param name="ACfg">Severity of the rule.</param>
/// <returns>One finding per function, on its declaration.</returns>
function CheckUnusedResults(ACalls: TKnownCalls; const ACfg: TLintConfig): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- names of severities and categories
  ;

const
  MSG_ONE = 'The only call of %s does not use its result (%s): %s. Look at the result there, or make %0:s a procedure';
  MSG_MANY = 'None of the %3:d calls of %0:s uses its result (%1:s): %2:s. Look at the result where a failure matters, or make %0:s a procedure';

  TRUTH_TYPES: TArray<string> = ['Boolean', 'BOOL', 'LongBool', 'HRESULT'];
  REFERENCE_STARTS = ['T', 'P'];  { TStrings, PChar; a TPoint among them costs a finding, no more }
  MAKERS: TArray<string> = ['Add', 'Append', 'Insert', 'New', 'Create', 'Make', 'Push', 'Register'];

function HasOutParameter(ARoutine: TKnownRoutine): Boolean;
begin
  Result:= False;
  for var LParameter: TKnownParameter in ARoutine.Parameters do
    if LParameter.IsByRef then Exit(True);
end;

function StartsWithMaker(const AName: string): Boolean;
begin
  Result:= False;
  for var LMaker: string in MAKERS do
    if StartsText(LMaker, AName) then Exit(True);
end;

{ AddItem gives back what it added: an offer to the caller, which a plain call may pass by. A Boolean says whether it worked. }
function GivesBackTheNewOne(ARoutine: TKnownRoutine): Boolean;
begin
  Result:= not MatchText(ARoutine.ResultType, TRUTH_TYPES) and StartsWithMaker(ARoutine.Name);
end;

{ AddPair(List, ..): TStrings gives back what it was given: made to be chained. }
function GivesBackItsArgument(ARoutine: TKnownRoutine): Boolean;
begin
  Result:= (ARoutine.Parameters <> nil) and SameText(ARoutine.Parameters[0].TypeName, ARoutine.ResultType) and
    CharInSet(ARoutine.ResultType[1], REFERENCE_STARTS);
end;

function IsNeverUsed(ARoutine: TKnownRoutine): Boolean;
begin
  var LType: string:= ARoutine.ResultType;
  if (LType = '') or SameText(LType, ARoutine.Owner) or HasOutParameter(ARoutine) or GivesBackTheNewOne(ARoutine) or
    GivesBackItsArgument(ARoutine) then Exit(False);
  for var LCall: TKnownCall in ARoutine.Calls do
    if not LCall.IsStatement then Exit(False);
  Result:= True;
end;

function FindingOf(ARoutine: TKnownRoutine; const ACfg: TLintConfig): TLintFinding;
begin
  Result:= Default(TLintFinding);
  Result.RuleId:= RULE_UNUSED_RESULT;
  Result.Severity:= ACfg.ApplySeverity(RULE_UNUSED_RESULT, V210_HINT);
  Result.FilePath:= ARoutine.Path;
  Result.StartLine:= ARoutine.Line;
  Result.StartCol:= ARoutine.Col;
  Result.EndLine:= ARoutine.Line;
  Result.EndCol:= ARoutine.Col + Length(ARoutine.Name);
  Result.SymbolName:= ARoutine.Name;
  Result.Message:= Format(if Length(ARoutine.Calls) = 1 then MSG_ONE else MSG_MANY,
    [ARoutine.Shown, ARoutine.ResultType, ARoutine.PlacesText, Length(ARoutine.Calls)]);
end;

function CheckUnusedResults(ACalls: TKnownCalls; const ACfg: TLintConfig): TArray<TLintFinding>;
begin
  Result:= nil;
  var LFound: TArray<TKnownRoutine>:= nil;
  for var LRoutine: TKnownRoutine in ACalls.Routines do
    if IsNeverUsed(LRoutine) then LFound:= LFound + [LRoutine];
  for var LRoutine: TKnownRoutine in ACalls.WithoutOtherUsers(RULE_UNUSED_RESULT, LFound) do Result:= Result + [FindingOf(LRoutine, ACfg)];
end;

end.