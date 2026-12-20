unit DRagLint.Explorer.Page;

{ drag-lint 2.0 -- Project Explorer: the page. Pure: the model in, one HTML text out.

  FRAME VERSION: the areas as plain lists. Still to fill: the three views, the map drawing and the header tools (design
  section 5). }

interface

uses
  DRagLint.Explorer.Types;

/// <summary>The whole page as one HTML document.</summary>
/// <param name="pModel">The finished model.</param>
/// <param name="pTourHtml">What TourHtml returned; '' leaves the tour out.</param>
/// <returns>7-bit text; style, script and data are inside and nothing is fetched.</returns>
/// <remarks>A unit with an empty Path gets no source link. The content policy allows inline style and script only.</remarks>
function ExplorerPageHtml(const pModel: TExplorerModel; const pTourHtml: string): string;

implementation

uses
  System.SysUtils, DRagLint.Charts.Text, DRagLint.Site.Html, DRagLint.Explorer.Html, DRagLint.Explorer.Script;

const
  LF = #10;
  PAGE_STYLE =
    ':root{color-scheme:light dark}body{font:14px "Segoe UI",system-ui,sans-serif;margin:16px 24px;max-width:1100px}' + LF +
    'h1{font-size:20px;margin:0}h2{font-size:16px;margin:20px 0 4px}p{margin:4px 0}li{margin:3px 0}.muted{opacity:.7}';

function SummaryText(const pSummary: TExplorerSummary): string;
begin
  if pSummary.Kind = eskNone then
    Exit('');
  Result:= ' - ' + HtmlEscape(pSummary.Text);
  if pSummary.Kind = eskClass then
    Result:= Result + ' <span class="muted">(from class ' + HtmlEscape(pSummary.Source) + ')</span>'
  else if pSummary.Kind = eskHeader then
    Result:= Result + ' <span class="muted">(header comment)</span>';
end;

function UnitItem(const pUnit: TExplorerUnit): string;
begin
  var Name:= HtmlEscape(pUnit.Name);
  if pUnit.Path <> '' then
    Name:= '<a href="' + RowHref(pUnit.Path, pUnit.Line) + '">' + Name + '</a>';
  Result:= '<li id="' + HtmlEscape(UnitHash(pUnit).Substring(1)) + '">' + Name + Format(' <span class="muted">%s, used by %d, %d classes</span>',
    [HtmlEscape(pUnit.RelPath), pUnit.Users, Length(pUnit.Classes)]) + SummaryText(pUnit.Summary) + '</li>' + LF;
end;

function AreaSection(const pModel: TExplorerModel; const pArea: TExplorerArea): string;
begin
  var SB:= TStringBuilder.Create;
  try
    SB.Append('<section id="').Append(HtmlEscape(AreaHash(pArea).Substring(1))).Append('"><h2>').Append(HtmlEscape(pArea.Name));
    SB.AppendFormat('</h2>' + LF + '<p class="muted">%d units. %s</p>' + LF + '<ul>' + LF, [Length(pArea.Units), HtmlEscape(pArea.Rule)]);
    for var U in pArea.Units do
      SB.Append(UnitItem(pModel.Units[U]));
    SB.Append('</ul></section>' + LF);
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

function ExplorerPageHtml(const pModel: TExplorerModel; const pTourHtml: string): string;
begin
  var Title:= HtmlEscape(pModel.Project);
  var SB:= TStringBuilder.Create;
  try
    SB.Append('<!DOCTYPE html>' + LF + '<html lang="en"><head><meta charset="utf-8">' + LF);
    SB.Append('<meta http-equiv="Content-Security-Policy" content="default-src ''none''; style-src ''unsafe-inline''; script-src ''unsafe-inline''">' + LF);
    SB.Append('<title>').Append(Title).Append(' - Project Explorer</title>' + LF + '<style>' + LF + PAGE_STYLE + LF + '</style></head>' + LF);
    SB.Append('<body><header><h1>').Append(Title).Append('</h1>' + LF);
    SB.AppendFormat('<p class="muted">%d units, %d areas, %d units left out. Index %s</p></header>' + LF, [Length(pModel.Units),
      Length(pModel.Areas), pModel.LeftOut, HtmlEscape(pModel.Fingerprint)]);
    if pTourHtml <> '' then
      SB.Append('<main id="tour">' + LF).Append(pTourHtml).Append(LF + '</main>' + LF);
    SB.Append('<main id="map">' + LF);
    for var A in pModel.Areas do
      SB.Append(AreaSection(pModel, A));
    SB.Append('</main>' + LF + '<script type="application/json" id="explorer-data">').Append(ExplorerJson(pModel)).Append('</script>' + LF);
    var Code:= ExplorerScript;
    if Code <> '' then
      SB.Append('<script>' + LF).Append(Code).Append(LF + '</script>' + LF);
    SB.Append('</body></html>' + LF);
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

end.
