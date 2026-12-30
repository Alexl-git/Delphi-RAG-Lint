unit DRagLint.Report.ChangePreview.Html;

{ drag-lint 2.15 -- lane PREVIEW315: the preview of a change as one HTML page. }

interface

uses
  DRagLint.Report.ChangePreview;

/// <summary>The preview as one HTML document.</summary>
/// <param name="pPreview">The judged preview.</param>
/// <returns>The counts per kind first, one section per kind below. Style and script are inside and nothing is fetched. It follows the
/// light or dark setting of the reader.</returns>
/// <remarks>Every place of the source is a draglint:// link: it opens the line in RAD Studio, from a browser and inside the IDE.</remarks>
function PreviewHtml(const pPreview: TChangePreview): string;

implementation

uses
  System.SysUtils, DRagLint.Charts.Text, DRagLint.Site.Html, DRagLint.Report.ChangePreview.Text;

const
  LF = #10;
  PAGE_STYLE =
    ':root{color-scheme:light dark;--bg:#f4f6f9;--card:#fff;--ink:#1b2430;--muted:#566274;--line:#c3ccd8;--soft:#e9edf3;--accent:#1d5fc2;--v0:#b3261e;--v1:#8a5300;--v2:#5b4b9a;--v3:#1f6b3a;--v4:#566274}' + LF +
    '@media (prefers-color-scheme:dark){:root{--bg:#12161c;--card:#1c232d;--ink:#e5e9ef;--muted:#a0acbb;--line:#46546a;--soft:#222a35;--accent:#82b1ff;--v0:#ff8a80;--v1:#f0b35e;--v2:#b9a9f5;--v3:#7fd69b;--v4:#a0acbb}}' + LF +
    '*{box-sizing:border-box}[hidden]{display:none!important}body{margin:0;background:var(--bg);color:var(--ink);font:14px/1.45 "Segoe UI",system-ui,sans-serif}' + LF +
    'h1{font-size:19px;margin:0;line-height:1.25;overflow-wrap:anywhere}h2{font-size:16px;margin:0 0 6px}p{margin:4px 0}.muted{color:var(--muted)}' + LF +
    'a{color:var(--accent);text-decoration:none}a:hover{text-decoration:underline}:focus-visible{outline:2px solid var(--accent);outline-offset:2px}input,select{font:inherit;color:inherit}' + LF +
    'header{padding:12px 20px;background:var(--card);border-bottom:1px solid var(--line)}#tools{display:none;flex-wrap:wrap;gap:8px 20px;align-items:center;margin-top:8px}.js #tools{display:flex}' + LF +
    '#find,#editor{padding:5px 10px;border:1px solid var(--line);border-radius:6px;background:var(--bg)}section{margin:14px 20px;padding:12px 16px;background:var(--card);border:1px solid var(--line);border-radius:8px;overflow-x:auto}' + LF +
    'table{border-collapse:collapse;font-variant-numeric:tabular-nums}th,td{padding:4px 14px 4px 0;text-align:right;border-bottom:1px solid var(--line)}th:first-child,td:first-child{text-align:left}tr:last-child td{font-weight:600;border:0}' + LF +
    'ul.places{margin:0;padding:0;list-style:none}ul.places>li{padding:6px 0;border-top:1px solid var(--soft);overflow-wrap:anywhere}ul.places p{margin:1px 0 0}.place{font:12px/1.5 Consolas,monospace}' + LF +
    '.v0,.v1,.v2,.v3,.v4{font-weight:600}.v0{color:var(--v0)}.v1{color:var(--v1)}.v2{color:var(--v2)}.v3{color:var(--v3)}.v4{color:var(--v4)}';
  PAGE_SCRIPT =
    '(()=>{const $=i=>document.getElementById(i),find=$("find"),editor=$("editor"),boxes=[...document.querySelectorAll("#tools input[type=checkbox]")];' + LF +
    'const filter=()=>{const q=find.value.trim().toLowerCase(),on=new Set(boxes.filter(b=>b.checked).map(b=>b.value));' +
    'document.querySelectorAll("ul.places>li").forEach(e=>{e.hidden=!on.has(e.dataset.v)||(q!==""&&!e.textContent.toLowerCase().includes(q));});' +
    'document.querySelectorAll("section.group").forEach(s=>{s.querySelector(".none").hidden=[...s.querySelectorAll("li")].some(e=>!e.hidden);});};' + LF +
    'find.oninput=filter;boxes.forEach(b=>b.onchange=filter);filter();' + LF +
    'const links=[...document.querySelectorAll("a.src")];links.forEach(a=>{a.dataset.h=a.getAttribute("href");});' + LF +
    'const place=()=>links.forEach(a=>{const u=new URL(a.dataset.h).searchParams;a.setAttribute("href",editor.value==="vscode"?"vscode://file/"+encodeURI(u.get("file").replace(/\\/g,"/"))+":"+u.get("line"):a.dataset.h);});' + LF +
    'try{if(localStorage.getItem("drag-lint-editor")==="VS Code"){editor.value="vscode";place();}}catch(e){}' + LF +
    'editor.onchange=()=>{place();try{localStorage.setItem("drag-lint-editor",editor.selectedOptions[0].text);}catch(e){}};' + LF + '})();';

type
  TPreviewPage = class
  strict private
    FPreview: TChangePreview;
    FText: TStringBuilder;
    procedure AddHead;
    procedure AddTable;
    procedure AddRow(const pName: string; const pCounts: TPreviewCounts);
    procedure AddGroup(pGroup: TPreviewGroup);
    procedure AddLimits;
  public
    constructor Create(const pPreview: TChangePreview);
    destructor Destroy; override;
    function Build: string;
  end;

function CountOf(const pCounts: TPreviewCounts): Integer;
begin
  Result:= 0;
  for var Number: Integer in pCounts do Inc(Result, Number);
end;

constructor TPreviewPage.Create(const pPreview: TChangePreview);
begin
  inherited Create;
  FPreview:= pPreview;
  FText:= TStringBuilder.Create;
end;

destructor TPreviewPage.Destroy;
begin
  FText.Free;
  inherited Destroy;
end;

procedure TPreviewPage.AddHead;
var
  Why: string;
begin
  var Verdict: TPreviewVerdict:= FPreview.Overall(Why);
  var Field: string:= HtmlEscape(FPreview.Change.Table + '.' + FPreview.Change.Field);
  FText.Append('<!DOCTYPE html>' + LF + '<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">' + LF);
  FText.Append('<meta http-equiv="Content-Security-Policy" content="default-src ''none''; style-src ''unsafe-inline''; script-src ''unsafe-inline''">' + LF);
  FText.Append('<title>Preview of a change - ').Append(Field).Append('</title>' + LF + '<style>' + LF + PAGE_STYLE + LF + '</style>' + LF);
  FText.Append('<script>document.documentElement.className="js"</script></head>' + LF + '<body>' + LF);
  FText.AppendFormat('<header><h1>%s: %s</h1><p><span class="v%d">%s</span> %s. Nothing was changed.</p>' + LF,
    [Field, HtmlEscape(FPreview.Change.Shown), Ord(Verdict), VERDICT_TEXTS[Verdict], HtmlEscape(Why)]);
  FText.Append('<div id="tools"><input id="find" type="search" aria-label="Filter the places" placeholder="Name, file or text">');
  for var Item: TPreviewVerdict:= pvBreaking to pvHarmless do
    FText.AppendFormat('<label><input type="checkbox" value="%d" checked> %s</label>', [Ord(Item), VERDICT_TEXTS[Item]]);
  FText.Append('<label class="muted">Open source in <select id="editor"><option value="ide">RAD Studio</option><option value="vscode">VS Code</option></select></label></div></header>' + LF);
end;

procedure TPreviewPage.AddRow(const pName: string; const pCounts: TPreviewCounts);
begin
  FText.Append('<tr><td>').Append(pName).Append('</td>');
  for var Verdict: TPreviewVerdict:= Low(TPreviewVerdict) to High(TPreviewVerdict) do
    if pCounts[Verdict] = 0 then FText.Append('<td class="muted">-</td>') else FText.AppendFormat('<td class="v%d">%d</td>', [Ord(Verdict), pCounts[Verdict]]);
  FText.Append('</tr>' + LF);
end;

procedure TPreviewPage.AddTable;
begin
  FText.Append('<section id="counts"><h2>What it touches</h2><table><thead><tr><th></th>');
  for var Verdict: TPreviewVerdict:= Low(TPreviewVerdict) to High(TPreviewVerdict) do FText.Append('<th>').Append(VERDICT_TEXTS[Verdict]).Append('</th>');
  FText.Append('</tr></thead><tbody>' + LF);
  for var Group: TPreviewGroup:= Low(TPreviewGroup) to High(TPreviewGroup) do
  begin
    var Counts: TPreviewCounts:= FPreview.CountsOf(Group);
    var All: Integer:= CountOf(Counts);
    if All > Counts[pvUntouched] then
      AddRow('<a href="#' + GROUP_NAMES[Group] + '">' + GROUP_TITLES[Group] + '</a>', Counts)
    else if All > 0 then
      AddRow(GROUP_TITLES[Group], Counts)
    else if Group in FPreview.NotLookedAt then
      FText.Append('<tr><td>').Append(GROUP_TITLES[Group]).Append('</td><td colspan="5" class="muted">not looked at</td></tr>' + LF);
  end;
  AddRow('all', FPreview.Totals);
  FText.Append('</tbody></table></section>' + LF);
end;

procedure TPreviewPage.AddGroup(pGroup: TPreviewGroup);
begin
  var Counts: TPreviewCounts:= FPreview.CountsOf(pGroup);
  if CountOf(Counts) = Counts[pvUntouched] then Exit;
  FText.AppendFormat('<section class="group" id="%s"><h2>%s</h2><p class="none muted" hidden>Nothing here passes the filter.</p><ul class="places">' + LF, [GROUP_NAMES[pGroup], GROUP_TITLES[pGroup]]);
  for var Place: TPreviewPlace in FPreview.Places do
  begin
    if (Place.Group <> pGroup) or (Place.Verdict = pvUntouched) then Continue;
    FText.AppendFormat('<li data-v="%d"><span class="v%d">%s</span> <b>%s</b>', [Ord(Place.Verdict), Ord(Place.Verdict), VERDICT_TEXTS[Place.Verdict], HtmlEscape(Place.Name)]);
    if Place.FileName <> '' then
    begin
      var Line: Integer:= if Place.Line > 0 then Place.Line else 1;
      FText.AppendFormat(' <a class="src place" href="%s" title="%s">%s(%d)</a>', [RowHref(Place.FileName, Line), HtmlEscape(PlaceText(Place)),
        HtmlEscape(ExtractFileName(Place.FileName)), Line]);
    end;
    FText.Append('<p>').Append(HtmlEscape(Place.Why)).Append('</p><p class="muted">').Append(HtmlEscape(Place.Detail)).Append('</p></li>' + LF);
  end;
  FText.Append('</ul></section>' + LF);
end;

procedure TPreviewPage.AddLimits;
begin
  FText.Append('<section id="limits"><h2>What this page does not see</h2><ul>' + LF);
  for var Item: string in MissingParts(FPreview) + FPreview.Limits do FText.Append('<li>').Append(HtmlEscape(Item)).Append('</li>' + LF);
  FText.Append('</ul><p class="muted">Repository: ').Append(HtmlEscape(FPreview.RepoFile));
  if FPreview.IndexFile <> '' then FText.Append('<br>Index: ').Append(HtmlEscape(FPreview.IndexFile));
  if FPreview.Database <> '' then FText.Append('<br>Database: ').Append(HtmlEscape(FPreview.Database));
  FText.Append('</p></section>' + LF);
end;

function TPreviewPage.Build: string;
begin
  AddHead;
  AddTable;
  for var Group: TPreviewGroup:= Low(TPreviewGroup) to High(TPreviewGroup) do AddGroup(Group);
  AddLimits;
  FText.Append('<script>' + LF + PAGE_SCRIPT + LF + '</script></body></html>' + LF);
  Result:= FText.ToString;
end;

function PreviewHtml(const pPreview: TChangePreview): string;
begin
  var Page: TPreviewPage:= TPreviewPage.Create(pPreview);
  try
    Result:= Page.Build;
  finally
    Page.Free;
  end;
end;

end.
