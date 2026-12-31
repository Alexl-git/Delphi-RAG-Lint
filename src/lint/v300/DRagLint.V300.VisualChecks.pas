unit DRagLint.V300.VisualChecks;

{ drag-lint 2.10 -- Form Check: the list of the visual rules that compare a form before and after a change. A new rule that implements
  IVisualCheck adds one line to each of the two routines; SimulateChange, font-replace and form-check need no change. }

interface

uses
  DRagLint.V300.VisualRun,
  DRagLint.Visual.Simulate;

/// <summary>Every visual rule that can look at a form in two states.</summary>
/// <param name="pRun">The forms of the project; not owned, must live longer than the result.</param>
/// <returns>The checks; all report, also rules that are OFF in lint-all.</returns>
function AllVisualChecks(const pRun: TVisualRun): TArray<IVisualCheck>;

/// <summary>The rules AllVisualChecks reports.</summary>
/// <returns>Their ids. form-check names the other rules of the category visual as not compared.</returns>
function VisualCheckRules: TArray<string>;

implementation

uses
  DRagLint.V300.VisualLoad,
  DRagLint.V300.VisualCut,  // dl:unit DRagLint.V300.VisualCut accepted -- the names of these constants belong to that unit
  DRagLint.V300.VisualOutside,  // dl:unit DRagLint.V300.VisualOutside accepted -- the names of these constants belong to that unit
  DRagLint.V300.VisualOverlap;  // dl:unit DRagLint.V300.VisualOverlap accepted -- the names of these constants belong to that unit

function AllVisualChecks(const pRun: TVisualRun): TArray<IVisualCheck>;
begin
  Result:= [TV300VisualCutRules.CheckOf(pRun), TV300VisualOverlapRules.CheckOf(pRun), TV300VisualOutsideRules.CheckOf(pRun), TV300VisualLoadRules.CheckOf(pRun)];
end;

function VisualCheckRules: TArray<string>;
begin
  Result:= [RULE_TEXT_CUT, RULE_CAPTION_CUT, RULE_LABEL_OVERLAP, RULE_CONTROL_OVERLAP, RULE_SAME_PLACE, RULE_OUTSIDE_PARENT, RULE_CUT_AT_OPEN, RULE_SCALED_AT_LOAD];
end;

end.
