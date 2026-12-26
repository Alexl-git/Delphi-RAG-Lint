unit DRagLint.Report.KnowledgeHtml;

{ drag-lint 2.9 -- lane KNOWMAP29: the knowledge map as one page (`ask knowledge-map --html`). Pure: the report in, one HTML text out. It holds
  no full path and no source link, so it can be passed on (with --no-names also without names). Works without its script; the script
  filters the table of all units and sorts it. }

interface

uses
  DRagLint.Report.Knowledge; // dl:unit DRagLint.Report.Knowledge accepted -- the report and its own texts (limits, formulas) belong together

/// <summary>The map as one HTML document.</summary>
/// <param name="pReport">The report.</param>
/// <returns>7-bit text; style and script are inside and nothing is fetched. It follows the light or dark setting of the reader.</returns>
/// <remarks>The filter looks at unit names and paths only, not at people: the page answers questions about units.</remarks>
function KnowledgeHtml(const pReport: TKnowledgeReport): string;

implementation

uses
  System.SysUtils, System.Character, DRagLint.Site.Html, DRagLint.Report.ChangeHistory, DRagLint.Report.KnowledgeText;

const
  LF = #10;
  LAST_ASCII = #126;
  MANY_PEOPLE = 3;

  PAGE_STYLE =
    ':root{color-scheme:light dark;--bg:#f4f6f9;--card:#fff;--ink:#1b2430;--muted:#566274;--line:#d5dbe4;--accent:#1d5fc2;--p1:#ffd9d2;--p2:#fff0c2;--p3:#d9f2dd}' + LF +
    '@media (prefers-color-scheme:dark){:root{--bg:#12161c;--card:#1c232d;--ink:#e5e9ef;--muted:#a0acbb;--line:#364150;--accent:#82b1ff;--p1:#6b2c22;--p2:#5c4a14;--p3:#214a2a}}' + LF +
    '*{box-sizing:border-box}[hidden]{display:none!important}' + LF +
    'body{margin:0;background:var(--bg);color:var(--ink);font:14px/1.5 "Segoe UI",system-ui,sans-serif}' + LF +
    'header,main{max-width:1200px;margin:0 auto;padding:14px 20px}h1{font-size:21px;margin:0}h2{font-size:17px;margin:26px 0 4px}p{margin:4px 0}.muted{color:var(--muted)}' + LF +
    '.so{background:var(--card);border:1px solid var(--line);border-left:4px solid var(--accent);border-radius:6px;padding:10px 16px;margin:12px 0}.so ul{margin:4px 0;padding-left:20px}' + LF +
    '.wide{overflow-x:auto;background:var(--card);border:1px solid var(--line);border-radius:6px}table{border-collapse:collapse;width:100%}' + LF +
    'th,td{padding:6px 12px;text-align:left;vertical-align:top;border-bottom:1px solid var(--line)}th{color:var(--muted);font-weight:600}tr:last-child td{border-bottom:0}' + LF +
    '.num{text-align:right;font-variant-numeric:tabular-nums}td small{display:block;color:var(--muted);overflow-wrap:anywhere}' + LF +
    '.c{display:inline-block;min-width:26px;padding:0 6px;border-radius:4px;text-align:center}.c1{background:var(--p1)}.c2{background:var(--p2)}.c3{background:var(--p3)}' + LF +
    '#find{display:none;font:inherit;color:inherit;width:280px;max-width:100%;margin:6px 0;padding:6px 10px;border:1px solid var(--line);border-radius:6px;background:var(--card)}.js #find{display:block}' + LF +
    'th button{font:inherit;color:inherit;border:0;background:none;padding:0;cursor:pointer}th[aria-sort] button{color:var(--accent)}' + LF +
    'th[aria-sort=descending] button::after{content:" \25BE"}th[aria-sort=ascending] button::after{content:" \25B4"}:focus-visible{outline:2px solid var(--accent);outline-offset:2px}';

  PAGE_SCRIPT =
    '(()=>{const find=document.getElementById("find"),table=document.getElementById("all"),body=table.tBodies[0],heads=[...table.tHead.rows[0].cells];' + LF +
    'find.oninput=()=>{const q=find.value.trim().toLowerCase();[...body.rows].forEach(r=>{r.hidden=q!==""&&!r.cells[0].textContent.toLowerCase().includes(q);});};' + LF +
    'heads.forEach((h,n)=>{if(h.dataset.plain!==undefined)return;const b=document.createElement("button");b.type="button";b.textContent=h.textContent;h.textContent="";h.append(b);' + LF +
    'b.onclick=()=>{const up=h.getAttribute("aria-sort")==="descending"||(n===0&&h.getAttribute("aria-sort")!=="ascending"),sign=up?1:-1;heads.forEach(x=>x.removeAttribute("aria-sort"));' +
    'h.setAttribute("aria-sort",up?"ascending":"descending");const val=r=>r.cells[n].textContent,num=h.className==="num";' +
    '[...body.rows].sort((x,y)=>sign*(num?parseFloat(val(x))-parseFloat(val(y)):val(x)<val(y)?-1:val(x)>val(y)?1:0)).forEach(r=>body.append(r));};});' + LF +
    '})();';

type
  { Writes one page. }
  TKnowledgePage = class
  strict private
    FReport: TKnowledgeReport;
    FText: TStringBuilder;
    procedure AddHead;
    procedure AddLines(const pTitle: string; const pLines: TArray<string>);
    procedure AddPeople(const pUnit: TKnowledgeUnit);
    procedure AddTable(const pId: string; const pPlaces: TArray<Integer>);
    procedure AddList(const pTitle, pWhy: string; const pPlaces: TArray<Integer>);
  public
    constructor Create(const pReport: TKnowledgeReport);
    destructor Destroy; override;
    function Build: string;
  end;

{ Names of people hold all letters of the world; the page stays 7-bit so that no redirection can damage it. }
function ToAscii(const pText: string): string;
begin
  var Out7:= TStringBuilder.Create(Length(pText));
  try
    var I:= 1;
    while I <= Length(pText) do
    begin
      if pText[I] <= LAST_ASCII then
        Out7.Append(pText[I])
      else if Char.IsHighSurrogate(pText, I - 1) and (I < Length(pText)) and Char.IsLowSurrogate(pText, I) then
      begin
        Out7.AppendFormat('&#%d;', [Integer(Char.ConvertToUtf32(pText, I - 1))]);
        Inc(I);
      end
      else
        Out7.AppendFormat('&#%d;', [Ord(pText[I])]);
      Inc(I);
    end;
    Result:= Out7.ToString;
  finally
    Out7.Free;
  end;
end;

constructor TKnowledgePage.Create(const pReport: TKnowledgeReport);
begin
  inherited Create;
  FReport:= pReport;
  FText:= TStringBuilder.Create;
end;

destructor TKnowledgePage.Destroy;
begin
  FText.Free;
  inherited;
end;

procedure TKnowledgePage.AddLines(const pTitle: string; const pLines: TArray<string>);
begin
  FText.AppendFormat('<h2>%s</h2><ul>' + LF, [pTitle]);
  for var Line in pLines do
    FText.AppendFormat('<li>%s</li>' + LF, [HtmlEscape(Line)]);
  FText.Append('</ul>' + LF);
end;

procedure TKnowledgePage.AddHead;
begin
  var Name:= HtmlEscape(FReport.Project);
  FText.Append('<!DOCTYPE html>' + LF + '<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">' + LF);
  FText.Append('<meta http-equiv="Content-Security-Policy" content="default-src ''none''; style-src ''unsafe-inline''; script-src ''unsafe-inline''">' + LF);
  FText.Append('<title>').Append(Name).Append(' - knowledge map</title>' + LF + '<style>' + LF + PAGE_STYLE + LF + '</style>' + LF);
  FText.Append('<script>document.documentElement.className="js"</script></head>' + LF + '<body>' + LF);
  FText.AppendFormat('<header><h1>Units at risk in %s: who has changed them</h1><p class="muted">%s</p><p class="muted">%s</p>' + LF,
    [Name, HtmlEscape(KnowledgeUnitsLine(FReport)), HtmlEscape(KnowledgeHistoryLine(FReport))]);
  var Limits:= FReport.Limits;
  FText.AppendFormat('<div class="so" id="limits"><p><b>%s</b></p><p>What the numbers cannot tell:</p><ul>' + LF, [HtmlEscape(Limits[0])]);
  for var I:= 1 to High(Limits) do
    FText.AppendFormat('<li>%s</li>' + LF, [HtmlEscape(Limits[I])]);
  FText.Append('</ul></div></header>' + LF);
end;

procedure TKnowledgePage.AddPeople(const pUnit: TKnowledgeUnit);
begin
  for var P in pUnit.People do
    FText.AppendFormat('<div>%s %d %% <span class="muted">(%d of %d; last 12 months %d of %d; last %s)</span></div>', [HtmlEscape(FReport.Names[P.Person]), pUnit.Share(P),
      P.Commits, pUnit.Commits, P.Recent, pUnit.Recent, UnixDay(P.Last)]);
end;

procedure TKnowledgePage.AddTable(const pId: string; const pPlaces: TArray<Integer>);
begin
  FText.AppendFormat('<div class="wide"><table%s><thead><tr><th>Unit</th><th class="num">Used by</th><th class="num">People</th><th>Last change</th>' +
    '<th data-plain>Who changed it: share of the commits</th></tr></thead><tbody>' + LF, [if pId = '' then '' else ' id="' + pId + '"']);
  for var I in pPlaces do
  begin
    var U:= FReport.Units[I];
    var Band:= if Length(U.People) > MANY_PEOPLE then MANY_PEOPLE else Length(U.People);
    FText.AppendFormat('<tr><td>%s<small>%s</small></td><td class="num">%d</td><td class="num"><span class="c c%d">%d</span></td><td>%s</td><td>', [HtmlEscape(U.Name),
      HtmlEscape(U.RelPath), U.UsedBy, Band, Length(U.People), if U.Commits = 0 then 'no counted commit' else UnixDay(U.Last)]);
    AddPeople(U);
    FText.Append('</td></tr>' + LF);
  end;
  FText.Append('</tbody></table></div>' + LF);
end;

procedure TKnowledgePage.AddList(const pTitle, pWhy: string; const pPlaces: TArray<Integer>);
begin
  FText.AppendFormat('<section><h2>%s</h2><p class="muted">%s</p>' + LF, [HtmlEscape(pTitle), HtmlEscape(pWhy)]);
  if Length(pPlaces) = 0 then
    FText.Append('<p>None.</p>' + LF)
  else
    AddTable('', pPlaces);
  FText.Append('</section>' + LF);
end;

function TKnowledgePage.Build: string;
begin
  AddHead;
  FText.Append('<main>' + LF);
  var Single:= FReport.SingleOwners;
  AddList(Format('Units with a single owner: %d of %d', [Length(Single), Length(FReport.Units)]),
    'The most used unit first: there a second person who knows the code helps most.', Single);
  if FReport.Options.IfLeaves <> '' then
  begin
    var Alone:= FReport.LeftAlone;
    AddList(Format('If %s leaves: %d unit(s) would have no other author', [FReport.Names[FReport.Leaver], Length(Alone)]),
      'A list for the handover: go through these units together, the most used one first.', Alone);
  end;
  FText.Append('<section><h2>All units</h2><p class="muted">Select a column head to sort by it.</p>' +
    '<input id="find" type="search" aria-label="Filter by unit or folder" placeholder="Filter by unit or folder">' + LF);
  var All: TArray<Integer>:= nil;
  for var I:= 0 to High(FReport.Units) do
    All:= All + [I];
  AddTable('all', All);
  FText.Append('</section>' + LF);
  AddLines('How each number is made', FReport.Formulas);
  if Length(FReport.Notes) > 0 then
    AddLines('Notes about this history', FReport.Notes);
  FText.Append('</main>' + LF + '<script>' + LF + PAGE_SCRIPT + LF + '</script>' + LF + '</body></html>' + LF);
  Result:= ToAscii(FText.ToString);
end;

function KnowledgeHtml(const pReport: TKnowledgeReport): string;
begin
  var Page:= TKnowledgePage.Create(pReport);
  try
    Result:= Page.Build;
  finally
    Page.Free;
  end;
end;

end.
