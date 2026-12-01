unit DRagLint.Lint.RepairTime;

{ drag-lint 1.62 -- G-52: estimated repair minutes per rule, stated as estimates in the lint summary / metrics.
  Owned by lane Q2RULES; lane LOOKUP-SPEC wrote this scaffold (commit 1, contract
  docs\superpowers\specs\2026-12-01-contracts-162.md section 10.4; owner may reshape). }

interface

/// <summary>Estimated repair minutes of one finding of a rule.</summary>
/// <param name="pRuleId">The rule id, as `rules --json` spells it.</param>
/// <returns>Minutes; 0 = no estimate. Scaffold: 0 for every rule.</returns>
/// <remarks>An estimate, printed as one; never a measurement. Pure; thread-safe.</remarks>
function RepairMinutes(const pRuleId: string): Integer;

implementation

const
  NO_ESTIMATE = 0;

function RepairMinutes(const pRuleId: string): Integer;  // dl:ok unused-parameter@0c17 -- REVIEWED 2026-11-30 v162 scaffold (LOOKUP-SPEC commit 1): stub body; the owning lane's implementation uses the parameter
begin
  Result:= NO_ESTIMATE;
end;

end.
