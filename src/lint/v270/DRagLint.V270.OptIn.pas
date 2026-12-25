unit DRagLint.V270.OptIn;

{ Which of the 2.7 NEWRULE27-A project rules a run evaluates. Each is OptedIn-gated in TProjectLintRules.Run: a rule the
  config leaves out is not entered at all. }

interface

uses
  DRagLint.Lint.Config
  ;

/// <summary>The 2.7 project rules this configuration keeps.</summary>
/// <param name="AConfig">The run's lint configuration; its enabled / disabled lists win over the default state.</param>
/// <returns>Rule ids for the opt-in list of TProjectLintRules.Run.</returns>
/// <remarks>The default state here and in the rule catalog must be the same.</remarks>
function V270OptIn(const AConfig: TLintConfig): TArray<string>;

implementation

uses
  DRagLint.V270.FieldNeverRead  // dl:ok uses-global-census@471f -- the default table names the rule id const of each rule unit
  , DRagLint.V270.ResetMisses  // dl:ok uses-global-census@c677 -- the default table names the rule id const of each rule unit
  , DRagLint.V270.OverrideDefault  // dl:ok uses-global-census@8410 -- the default table names the rule id const of each rule unit
  ;

type
  TRuleState = record
    Id : string;
    Off: Boolean;   { OFF by default }
  end;

const
  RULES: array[0..2] of TRuleState = (
    (Id: FIELD_WRITTEN_NEVER_READ_RULE; Off: False),
    (Id: RESET_MISSES_FIELD_RULE;       Off: True),
    (Id: OVERRIDE_CHANGES_DEFAULT_RULE; Off: True));

function V270OptIn(const AConfig: TLintConfig): TArray<string>;
begin
  Result:= nil;
  for var R: TRuleState in RULES do
    if AConfig.ShouldKeep(R.Id, R.Off) then Result:= Result + [R.Id];
end;

end.
