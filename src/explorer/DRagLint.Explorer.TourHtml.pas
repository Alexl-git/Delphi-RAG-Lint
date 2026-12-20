unit DRagLint.Explorer.TourHtml;

{ drag-lint 2.0 -- Project Explorer: the tour as HTML.

  FRAME VERSION: heading and sentence of each step. Still to fill: the links and the facts. }

interface

uses
  DRagLint.Explorer.Types;

/// <summary>The tour as an HTML fragment for the Tour tab of the page.</summary>
/// <param name="pModel">A model after PlanTour.</param>
/// <returns>'' without steps. Else one element <c>&lt;section class="step" id="step-N"&gt;</c> for each step, N from 1, with nothing
/// around them; readable without script.</returns>
/// <remarks>Texts pass HtmlEscape; links are UnitHash / AreaHash / TourHash. No style, script, event attribute or full path: the
/// page owns the CSS of <c>.step</c> and the moving between steps.</remarks>
function TourHtml(const pModel: TExplorerModel): string;

implementation

uses
  System.SysUtils, DRagLint.Site.Html;

const
  STEP = '<section class="step" id="step-%d"><h2>%s</h2><p>%s</p></section>'#10;

function TourHtml(const pModel: TExplorerModel): string;
begin
  var Parts: TArray<string>;
  SetLength(Parts, Length(pModel.Tour));
  for var S:= 0 to High(pModel.Tour) do
    Parts[S]:= Format(STEP, [S + 1, HtmlEscape(pModel.Tour[S].Title), HtmlEscape(pModel.Tour[S].Why)]);
  Result:= string.Join('', Parts);
end;

end.
