unit DRagLint.V300.VisualChecks;

{ drag-lint 2.10 -- Form Check: the list of the visual rules that compare a form before and after a change. A new rule that implements
  IVisualCheck adds one line here; SimulateChange and font-replace need no change. }

interface

uses
  DRagLint.V300.VisualRun,
  DRagLint.Visual.Simulate;

/// <summary>Every visual rule that can look at a form in two states.</summary>
/// <param name="pRun">The forms of the project; not owned, must live longer than the result.</param>
/// <returns>The checks; all report, also rules that are OFF in lint-all.</returns>
function AllVisualChecks(const pRun: TVisualRun): TArray<IVisualCheck>;

implementation

uses
  DRagLint.V300.VisualCut,
  DRagLint.V300.VisualOutside,
  DRagLint.V300.VisualOverlap;

function AllVisualChecks(const pRun: TVisualRun): TArray<IVisualCheck>;
begin
  Result:= [TV300VisualCutRules.CheckOf(pRun), TV300VisualOverlapRules.CheckOf(pRun), TV300VisualOutsideRules.CheckOf(pRun)];
end;

end.
