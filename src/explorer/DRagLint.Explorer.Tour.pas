unit DRagLint.Explorer.Tour;

{ drag-lint 2.0 -- Project Explorer: plans the guided tour. Pure: no database, no markup.

  FRAME VERSION: no steps, so the page shows no tour. Still to fill: the steps of design section 7. }

interface

uses
  DRagLint.Explorer.Types;

/// <summary>Fills pModel.Tour with at most EXPLORER_TOUR_STEPS steps.</summary>
/// <param name="pModel">A model whose areas are final; only Tour changes.</param>
/// <remarks>Reads Units, Links, Areas and Facts. A step without data is left out. Every name and number in a step comes from
/// the model. An empty tour is valid: the page then has no tour.</remarks>
procedure PlanTour(var pModel: TExplorerModel);

implementation

procedure PlanTour(var pModel: TExplorerModel);
begin
  pModel.Tour:= nil;
end;

end.
