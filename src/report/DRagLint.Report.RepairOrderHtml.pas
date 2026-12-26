unit DRagLint.Report.RepairOrderHtml;

{ drag-lint 2.8 -- lane RISK28: `metrics --repair-order --html`, one page. Pure: the report in, one HTML text out. Works without its
  script; the script switches between units and routines, filters, copies a command and swaps the link target for another editor. }

interface

uses
  DRagLint.Report.RepairOrder; // dl:unit DRagLint.Report.RepairOrder accepted -- the factor and severity names belong to the model; every form of the answer prints the same ones

/// <summary>The order as one HTML document.</summary>
/// <param name="pReport">The report.</param>
/// <param name="pTop">The entries per list; 0 = all.</param>
/// <returns>Style and script are inside and nothing is fetched. It follows the light or dark setting of the reader.</returns>
/// <remarks>The places are draglint:// links whose text is the line.</remarks>
function RepairOrderHtml(const pReport: TRepairReport; pTop: Integer): string;

implementation

uses
  System.SysUtils, DRagLint.Charts.Text, DRagLint.Site.Html, DRagLint.Report.RepairOrderText;

const
  LF = #10;
  SHORT_ID = 12;

  PAGE_STYLE =
    ':root{color-scheme:light dark;--bg:#f4f6f9;--card:#fff;--ink:#1b2430;--muted:#566274;--line:#d5dbe4;--soft:#e9edf3;--accent:#1d5fc2;--onaccent:#fff}' + LF +
    '@media (prefers-color-scheme:dark){:root{--bg:#12161c;--card:#1c232d;--ink:#e5e9ef;--muted:#a0acbb;--line:#364150;--soft:#222a35;--accent:#82b1ff;--onaccent:#0d1726}}' + LF +
    '*{box-sizing:border-box}[hidden]{display:none!important}' + LF +
    'body{margin:0;background:var(--bg);color:var(--ink);font:14px/1.45 "Segoe UI",system-ui,sans-serif}' + LF +
    'h1{font-size:19px;margin:0;line-height:1.2}h2{font-size:17px;margin:0 0 6px}h3{font-size:14px;margin:12px 0 4px}p{margin:4px 0}.muted{color:var(--muted)}' + LF +
    'a{color:var(--accent);text-decoration:none}a:hover{text-decoration:underline}:focus-visible{outline:2px solid var(--accent);outline-offset:2px}' + LF +
    'button,select,input{font:inherit;color:inherit}' + LF +
    'header{display:flex;flex-wrap:wrap;align-items:center;gap:8px 20px;padding:10px 20px;background:var(--card);border-bottom:1px solid var(--line)}' + LF +
    '#tools{display:none;flex:1;flex-wrap:wrap;align-items:center;gap:8px 20px;justify-content:flex-end}.js #tools{display:flex}' + LF +
    '#tabs{display:flex;border:1px solid var(--line);border-radius:6px;overflow:hidden}#tabs button{padding:5px 14px;border:0;background:none;cursor:pointer}' +
    '#tabs button[aria-pressed=true]{background:var(--accent);color:var(--onaccent);font-weight:600}' + LF +
    '#find,#editor{padding:6px 10px;border:1px solid var(--line);border-radius:6px;background:var(--bg)}#find{width:240px}' + LF +
    'main{max-width:1300px;margin:0 auto;padding:14px 20px}section{margin-bottom:28px}' + LF +
    'details{background:var(--card);border:1px solid var(--line);border-radius:8px;margin:6px 0;padding:0 14px}details[open]{padding-bottom:12px}' + LF +
    'summary{cursor:pointer;padding:8px 0;overflow-wrap:anywhere}summary b{font-size:15px}summary .why{display:block;color:var(--muted);margin-left:16px}' + LF +
    '.n{color:var(--muted);margin-left:10px;font-variant-numeric:tabular-nums}.wide{overflow-x:auto}' + LF +
    'table{border-collapse:collapse;font-size:13px}th{text-align:left;color:var(--muted);font-weight:600}th,td{padding:3px 16px 3px 0;vertical-align:top;border-bottom:1px solid var(--soft)}' + LF +
    'td.num,th.num{text-align:right;font-variant-numeric:tabular-nums}code{font:12px/1.5 Consolas,monospace;overflow-wrap:anywhere}' + LF +
    '.cmd{display:flex;gap:10px;align-items:baseline;margin:3px 0}.cmd button{display:none;border:1px solid var(--line);border-radius:4px;background:var(--bg);padding:0 8px;cursor:pointer}.js .cmd button{display:inline-block}' + LF +
    '.sort{width:100%;background:var(--card)}.sort th button{border:0;background:none;padding:2px 0;color:var(--muted);font-weight:600;cursor:pointer}.sort th[aria-sort] button{color:var(--accent)}' + LF +
    '.sort th[aria-sort=descending] button::after{content:" \25BE"}.sort th[aria-sort=ascending] button::after{content:" \25B4"}';

  PAGE_SCRIPT =
    '(()=>{const $=i=>document.getElementById(i),tabs=[...document.querySelectorAll("#tabs button")],find=$("find"),editor=$("editor");' + LF +
    'const show=id=>tabs.forEach(t=>{const on=t.dataset.v===id;t.setAttribute("aria-pressed",on);$(t.dataset.v).hidden=!on;});' + LF +
    'tabs.forEach(t=>t.onclick=()=>show(t.dataset.v));show("units");' + LF +
    'find.oninput=()=>{const q=find.value.trim().toLowerCase();document.querySelectorAll("[data-k]").forEach(e=>{e.hidden=q!==""&&!e.dataset.k.includes(q);});};' + LF +
    'const links=[...document.querySelectorAll("a.src")];links.forEach(a=>{a.dataset.h=a.getAttribute("href");});' + LF +
    'const place=()=>links.forEach(a=>{const u=new URL(a.dataset.h).searchParams;a.href=editor.value==="vscode"?"vscode://file/"+encodeURI(u.get("file").replace(/\\/g,"/"))+":"+u.get("line"):a.dataset.h;});' + LF +
    'try{if(localStorage.getItem("drag-lint-editor")==="VS Code"){editor.value="vscode";place();}}catch(e){}' + LF +
    'editor.onchange=()=>{place();try{localStorage.setItem("drag-lint-editor",editor.selectedOptions[0].text);}catch(e){}};' + LF +
    'document.querySelectorAll(".cmd button").forEach(b=>b.onclick=()=>{const c=b.previousElementSibling,r=document.createRange();r.selectNodeContents(c);' +
    'const s=getSelection();s.removeAllRanges();s.addRange(r);b.textContent=document.execCommand("copy")?"Copied":"Selected";});' + LF +
    'document.querySelectorAll("table.sort").forEach(t=>{const heads=[...t.tHead.rows[0].cells],body=t.tBodies[0];heads.forEach((h,n)=>{const b=document.createElement("button");' +
    'b.type="button";b.textContent=h.textContent;h.textContent="";h.append(b);b.onclick=()=>{const down=h.getAttribute("aria-sort")!==(n?"descending":"ascending")?n>0:n===0,sign=down?-1:1;' +
    'heads.forEach(x=>x.removeAttribute("aria-sort"));h.setAttribute("aria-sort",down?"descending":"ascending");' +
    'const val=r=>r.cells[n].textContent,num=r=>{const v=parseFloat(val(r));return isNaN(v)?-1:v;};' +
    '[...body.rows].sort((x,y)=>sign*(n?num(x)-num(y):val(x).localeCompare(val(y)))).forEach(r=>body.append(r));};});});' + LF +
    '})();';

type
  { Writes one page. }
  TRepairPage = class
  strict private
    FReport: TRepairReport;
    FTop: Integer;
    FText: TStringBuilder;
    procedure AddHead;
    procedure AddNumbers(const pEntry: TRepairEntry);
    procedure AddFindings(const pEntry: TRepairEntry);
    procedure AddCommits(const pEntry: TRepairEntry);
    procedure AddEntry(pPlace: Integer; const pEntry: TRepairEntry; pIsUnit: Boolean);
    procedure AddList(const pEntries: TArray<TRepairEntry>; pIsUnit: Boolean);
    procedure AddTable(const pEntries: TArray<TRepairEntry>);
    procedure AddAbout;
  public
    constructor Create(const pReport: TRepairReport; pTop: Integer);
    destructor Destroy; override;
    function Build: string;
  end;

function FactorCell(const pEntry: TRepairEntry; pFactor: TRepairFactor): string;
begin
  Result:= if pFactor in pEntry.Known then PlainNumber(pEntry.Factors[pFactor], 2) else 'not known';
end;

constructor TRepairPage.Create(const pReport: TRepairReport; pTop: Integer);
begin
  inherited Create;
  FReport:= pReport;
  FTop:= pTop;
  FText:= TStringBuilder.Create;
end;

destructor TRepairPage.Destroy;
begin
  FText.Free;
  inherited;
end;

procedure TRepairPage.AddHead;
begin
  var Name:= HtmlEscape(ChangeFileExt(ExtractFileName(FReport.Options.DbPath), ''));
  FText.Append('<!DOCTYPE html>' + LF + '<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">' + LF);
  FText.Append('<meta http-equiv="Content-Security-Policy" content="default-src ''none''; style-src ''unsafe-inline''; script-src ''unsafe-inline''">' + LF);
  FText.Append('<title>').Append(Name).Append(' - repair order</title>' + LF + '<style>' + LF + PAGE_STYLE + LF + '</style>' + LF);
  FText.Append('<script>document.documentElement.className="js"</script></head>' + LF + '<body>' + LF);
  FText.AppendFormat('<header><div><h1>Where to start in %s</h1><p class="muted">%d findings in %d units (%s)</p></div>' + LF,
    [Name, FReport.FindingsTotal, Length(FReport.Units), HtmlEscape(FReport.Source)]);
  FText.Append('<div id="tools"><div id="tabs" role="group" aria-label="Views"><button type="button" data-v="units">Units</button>' +
    '<button type="button" data-v="routines">Routines</button><button type="button" data-v="about">How it is counted</button></div>' + LF +
    '<input id="find" type="search" aria-label="Filter by name or rule" placeholder="Filter by name or rule">' + LF +
    '<label class="muted">Open source in <select id="editor"><option value="ide">RAD Studio</option><option value="vscode">VS Code</option></select></label></div></header>' + LF);
end;

procedure TRepairPage.AddNumbers(const pEntry: TRepairEntry);
begin
  FText.Append('<h3>Numbers</h3><div class="wide"><table><tr><th class="num">F findings</th>');
  for var F:= Low(TRepairFactor) to High(TRepairFactor) do
    FText.AppendFormat('<th class="num">%s %s</th>', [FACTOR_LETTERS[F], FACTOR_NAMES[F]]);
  FText.AppendFormat('<th class="num">priority</th></tr><tr><td class="num">%s</td>', [PlainNumber(pEntry.Weight, 2)]);
  for var F:= Low(TRepairFactor) to High(TRepairFactor) do
    FText.AppendFormat('<td class="num">%s</td>', [FactorCell(pEntry, F)]);
  FText.AppendFormat('<td class="num">%s</td></tr></table></div><p class="muted">%s</p>' + LF, [PlainNumber(pEntry.Priority, 1), HtmlEscape(FReport.Formula)]);
end;

procedure TRepairPage.AddFindings(const pEntry: TRepairEntry);
begin
  FText.Append('<h3>Findings</h3><div class="wide"><table><tr><th class="num">Line</th><th>Severity</th><th>Rule</th><th>Message</th></tr>' + LF);
  for var F in pEntry.Findings do
    FText.AppendFormat('<tr><td class="num"><a class="src" href="%s">%d</a></td><td>%s</td><td>%s</td><td>%s</td></tr>' + LF,
      [RowHref(pEntry.FilePath, F.Line), F.Line, SEVERITY_NAMES[F.Severity], HtmlEscape(F.Rule), HtmlEscape(F.Message)]);
  FText.Append('</table></div>' + LF);
end;

procedure TRepairPage.AddCommits(const pEntry: TRepairEntry);
begin
  if Length(pEntry.Commits) = 0 then
    Exit;
  FText.AppendFormat('<h3>Commits of the %s</h3><p class="muted">Look one up with %s</p><div class="wide"><table><tr><th>Day</th><th>Commit</th><th class="num">counts</th></tr>' + LF,
    [if pEntry.OwnChanges then 'routine' else 'file', '<code>git show &lt;commit&gt;</code> or <code>hg log -p -r &lt;commit&gt;</code>']);
  for var C in pEntry.Commits do
    FText.AppendFormat('<tr><td>%s</td><td><code title="%s">%s</code></td><td class="num">%s</td></tr>' + LF, [C.Day, C.Id, Copy(C.Id, 1, SHORT_ID), PlainNumber(C.Weight, 2)]);
  FText.Append('</table></div>' + LF);
end;

procedure TRepairPage.AddEntry(pPlace: Integer; const pEntry: TRepairEntry; pIsUnit: Boolean);
begin
  FText.AppendFormat('<details data-k="%s"><summary>%d. <b>%s</b><span class="n">priority %s</span><span class="n">by number of findings alone: place %d</span><span class="why">%s</span></summary>' + LF,
    [HtmlEscape((pEntry.Name + ' ' + string.Join(' ', pEntry.Rules)).ToLowerInvariant), pPlace, HtmlEscape(pEntry.Name), PlainNumber(pEntry.Priority, 1), pEntry.PlaceByCount,
     HtmlEscape(pEntry.Why(pIsUnit, FReport.Weights.HalfLifeDays))]);
  FText.AppendFormat('<p><a class="src" href="%s">%s:%d</a></p>' + LF, [RowHref(pEntry.FilePath, pEntry.Line), HtmlEscape(pEntry.FilePath), pEntry.Line]);
  FText.Append('<h3>Next step</h3>');
  for var Step in FReport.NextSteps(pEntry, pIsUnit) do
    FText.AppendFormat('<div class="cmd"><code>%s</code><button type="button">Copy</button></div>' + LF, [HtmlEscape(Step)]);
  AddNumbers(pEntry);
  AddFindings(pEntry);
  AddCommits(pEntry);
  FText.Append('</details>' + LF);
end;

procedure TRepairPage.AddTable(const pEntries: TArray<TRepairEntry>);
begin
  FText.AppendFormat('<h3>All %d as a table</h3><p class="muted">Select a column head to sort by it.</p><div class="wide"><table class="sort"><thead><tr><th>Name</th>', [Length(pEntries)]);
  for var Head in ['Priority', 'Findings', 'F', 'Commits', 'C', 'Callers', 'Complexity', 'Lines', 'T'] do
    FText.AppendFormat('<th class="num">%s</th>', [Head]);
  FText.Append('</tr></thead><tbody>' + LF);
  for var E in pEntries do
    FText.AppendFormat('<tr data-k="%s"><td>%s</td><td class="num">%s</td><td class="num">%d</td><td class="num">%s</td><td class="num">%d</td><td class="num">%s</td>' +
      '<td class="num">%d</td><td class="num">%d</td><td class="num">%d</td><td class="num">%s</td></tr>' + LF,
      [HtmlEscape((E.Name + ' ' + string.Join(' ', E.Rules)).ToLowerInvariant), HtmlEscape(E.Name), PlainNumber(E.Priority, 1), Length(E.Findings), PlainNumber(E.Weight, 1),
       Length(E.Commits), FactorCell(E, rfChange), E.Callers, E.Complexity, E.Lines, FactorCell(E, rfNoTest)]);
  FText.Append('</tbody></table></div>' + LF);
end;

procedure TRepairPage.AddList(const pEntries: TArray<TRepairEntry>; pIsUnit: Boolean);
begin
  var Shown:= ShownCount(Length(pEntries), FTop);
  FText.AppendFormat('<section id="%s"><h2>%s</h2><p class="muted">The first %d of %d with findings. Select one to see its numbers, its findings and the commands for the next step.</p>' + LF,
    [if pIsUnit then 'units' else 'routines', if pIsUnit then 'Units' else 'Routines', Shown, Length(pEntries)]);
  for var I:= 0 to Shown - 1 do
    AddEntry(I + 1, pEntries[I], pIsUnit);
  AddTable(pEntries);
  FText.Append('</section>' + LF);
end;

procedure TRepairPage.AddAbout;
begin
  FText.AppendFormat('<section id="about"><h2>How it is counted</h2><p><code>%s</code></p>' + LF, [HtmlEscape(FReport.Formula)]);
  for var Line in FReport.Legend do
    FText.AppendFormat('<p>%s</p>' + LF, [HtmlEscape(Line)]);
  FText.Append('<p>An order to begin with, not a grade: the numbers compare places in this project and say nothing about its quality.</p>' + LF);
  FText.AppendFormat('<p class="muted">History: %s</p><p class="muted">Tests: %s</p>' + LF, [HtmlEscape(HistoryLine(FReport)), HtmlEscape(TestsLine(FReport))]);
  for var Note in FReport.Notes do
    FText.AppendFormat('<p class="muted">Note: %s</p>' + LF, [HtmlEscape(Note)]);
  if FReport.OutsideIndex > 0 then
    FText.AppendFormat('<p class="muted">%d more findings are in files this index does not hold.</p>' + LF, [FReport.OutsideIndex]);
  FText.Append('<p class="muted">Weights: "repair_order" in drag-lint-lint.json.</p></section>' + LF);
end;

function TRepairPage.Build: string;
begin
  AddHead;
  FText.Append('<main>' + LF);
  AddList(FReport.Units, True);
  AddList(FReport.Routines, False);
  AddAbout;
  FText.Append('</main>' + LF + '<script>' + LF + PAGE_SCRIPT + LF + '</script>' + LF + '</body></html>' + LF);
  Result:= FText.ToString;
end;

function RepairOrderHtml(const pReport: TRepairReport; pTop: Integer): string;
begin
  var Page:= TRepairPage.Create(pReport, pTop);
  try
    Result:= Page.Build;
  finally
    Page.Free;
  end;
end;

end.
