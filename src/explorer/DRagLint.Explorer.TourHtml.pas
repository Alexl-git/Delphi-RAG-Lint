unit DRagLint.Explorer.TourHtml;

{ drag-lint 2.0 -- Project Explorer: the tour as HTML. }

interface

uses
  DRagLint.Explorer.Types;

/// <summary>The tour as an HTML fragment for the Tour tab of the page.</summary>
/// <param name="pModel">A model after PlanTour.</param>
/// <returns>'' without steps. Else one element <c>&lt;section class="step" id="step-N"&gt;</c> for each step, N from 1, with nothing
/// around them; readable without script. Inside: the heading, the sentence in <c>p.why</c>, the facts in <c>ul.facts</c> (in the data step
/// the units of a table are links), the links in <c>p.open</c>. A list without entries is left out.</returns>
/// <remarks>
/// Texts pass HtmlEscape; links are UnitHash / AreaHash. No style, script, event attribute or full path: the
/// page owns the CSS of <c>.step</c> and the moving between steps.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Explorer.Execute (DRagLint.CLI.Explorer.pas), DRagLint.Explorer.Wiki.TExplorerWiki.LinkedTour (DRagLint.Explorer.Wiki.pas)</para>
/// <para>Calls: DRagLint.Explorer.TourHtml.AddStep, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0</para>
/// <para>Returns: SB.ToString</para>
/// <seealso cref="DRagLint.Explorer.TourHtml.AddStep"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
/// <seealso cref="System.SysUtils.TStringBuilder.ToString"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function TourHtml(const pModel: TExplorerModel): string;

implementation

uses
  System.SysUtils, DRagLint.Site.Html, DRagLint.Explorer.Html, DRagLint.Explorer.Tour;

const
  LF = #10;

function LinkHtml(const pModel: TExplorerModel; const pLink: TExplorerTourLink): string;
begin
  var Hash:= if pLink.Target = extArea then AreaHash(pModel.Areas[pLink.Index]) else UnitHash(pModel.Units[pLink.Index]);
  Result:= '<a href="' + Hash + '">' + HtmlEscape(pLink.Text) + '</a>';
end;

{ a fact of the data step: the names of the units at its end become links }
function TableFact(const pModel: TExplorerModel; const pFact: string; const pTable: TExplorerTable): string;
begin
  var Names:= TableUnitNames(pModel, pTable);
  if (Names = '') or not pFact.EndsWith(Names) then
    Exit(HtmlEscape(pFact));
  var Links: TArray<string>;
  for var U in pTable.Units do
    Links:= Links + ['<a href="' + UnitHash(pModel.Units[U]) + '">' + HtmlEscape(pModel.Units[U].Name) + '</a>'];
  Result:= HtmlEscape(pFact.Substring(0, Length(pFact) - Length(Names))) + string.Join(', ', Links) + '.';
end;

function FactHtml(const pModel: TExplorerModel; const pStep: TExplorerTourStep; pFact: Integer): string;
begin
  Result:= if (pStep.Kind = TOUR_DATA) and (pFact < Length(pModel.Facts.Tables)) then
    TableFact(pModel, pStep.Facts[pFact], pModel.Facts.Tables[pFact]) else HtmlEscape(pStep.Facts[pFact]);
end;

procedure AddStep(const pModel: TExplorerModel; pStep: Integer; const pOut: TStringBuilder);
begin
  var Step:= pModel.Tour[pStep];
  pOut.Append('<section class="step" id="step-').Append(pStep + 1).Append('"><h2>').Append(HtmlEscape(Step.Title)).Append('</h2>' + LF);
  pOut.Append('<p class="why">').Append(HtmlEscape(Step.Why)).Append('</p>' + LF);
  if Step.Facts <> nil then
  begin
    pOut.Append('<ul class="facts">' + LF);
    for var F:= 0 to High(Step.Facts) do
      pOut.Append('<li>').Append(FactHtml(pModel, Step, F)).Append('</li>' + LF);
    pOut.Append('</ul>' + LF);
  end;
  if Step.Links <> nil then
  begin
    var Links: TArray<string>;
    for var Link in Step.Links do
      Links:= Links + [LinkHtml(pModel, Link)];
    pOut.Append('<p class="open">Open next: ').Append(string.Join(', ', Links)).Append('</p>' + LF);
  end;
  pOut.Append('</section>' + LF);
end;

function TourHtml(const pModel: TExplorerModel): string;
begin
  var SB:= TStringBuilder.Create;
  try
    for var S:= 0 to High(pModel.Tour) do
      AddStep(pModel, S, SB);
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

end.
