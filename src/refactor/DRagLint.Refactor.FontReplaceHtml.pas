unit DRagLint.Refactor.FontReplaceHtml;

{ drag-lint 2.8 -- lane FONTREPL28: the plan of `font-replace` as one page with a check box per place.

  The page never writes. In the DL Console it sends the plan id and the ids of the ticked places over the viewer bridge; anywhere
  else it shows the text of a --select file. }

interface

uses
  DRagLint.Refactor.FontReplace;

/// <summary>Writes the page of a plan.</summary>
/// <param name="pPlan">The plan.</param>
/// <param name="pObstacle">Why it cannot be applied as it is; '' = it can.</param>
/// <param name="pSizeText">What happens to the sizes, one sentence.</param>
/// <returns>A complete page in 7-bit ASCII; it loads nothing.</returns>
function FontPlanToHtml(const pPlan: TFontPlan; const pObstacle, pSizeText: string): string;

implementation

uses
  System.SysUtils
, DRagLint.Charts.Text { RowHref }
, DRagLint.Site.Html
  ;

const
  LF = #10;
  PAGE_STYLE =
    ':root{color-scheme:light dark;--bg:#f4f6f9;--card:#fff;--ink:#1b2430;--muted:#566274;--line:#d5dbe4;--accent:#1d5fc2;--onaccent:#fff;--warn:#985000;--bad:#b92c3b}' + LF +
    '@media (prefers-color-scheme:dark){:root{--bg:#12161c;--card:#1c232d;--ink:#e5e9ef;--muted:#a0acbb;--line:#364150;--accent:#82b1ff;--onaccent:#0d1726;--warn:#eeb062;--bad:#ff8b95}}' + LF +
    '*{box-sizing:border-box}[hidden]{display:none!important}body{margin:0;background:var(--bg);color:var(--ink);font:14px/1.45 "Segoe UI",system-ui,sans-serif}' + LF +
    'h1{font-size:19px;margin:0}h2{font-size:17px;margin:22px 0 6px}p{margin:4px 0}.muted{color:var(--muted)}.warn{color:var(--warn)}.bad{color:var(--bad)}a{color:var(--accent)}' + LF +
    'header{position:sticky;top:0;padding:10px 20px;background:var(--card);border-bottom:1px solid var(--line)}main{max-width:1300px;margin:0 auto;padding:4px 20px 40px}' + LF +
    'button{font:inherit;padding:5px 14px;margin:6px 8px 0 0;border:1px solid var(--line);border-radius:6px;background:var(--bg);color:inherit;cursor:pointer}' +
    '#go{background:var(--accent);color:var(--onaccent);font-weight:600}button:disabled{opacity:.5;cursor:default}' + LF +
    '.place{background:var(--card);border:1px solid var(--line);border-radius:8px;margin:6px 0;padding:8px 14px 8px 38px;overflow-wrap:anywhere}' +
    '.place input{float:left;margin:4px 0 0 -24px}textarea{width:100%;height:180px;font:13px Consolas,monospace;background:var(--card);color:inherit;border:1px solid var(--line)}';

  { without the host the page can only show the choice; `v` is the bridge version of DragLint.Plugin.ChartHost }
  PAGE_SCRIPT =
    '(()=>{const $=i=>document.getElementById(i),boxes=[...document.querySelectorAll("input[data-id]")],host=window.chrome&&window.chrome.webview,plan=document.body.dataset.plan;' + LF +
    'const ids=()=>boxes.filter(b=>b.checked).map(b=>b.dataset.id);' + LF +
    'const show=()=>{const n=ids().length;$("go").textContent=(host?"Replace selected (":"Show the selection (")+n+")";$("go").disabled=n===0;};' + LF +
    'boxes.forEach(b=>b.onchange=show);$("all").onclick=()=>{boxes.forEach(b=>b.checked=true);show();};$("none").onclick=()=>{boxes.forEach(b=>b.checked=false);show();};' + LF +
    '$("go").onclick=()=>{if(host){host.postMessage({v:1,kind:"replace-fonts",plan:plan,ids:ids()});return;}' + LF +
    '$("text").value="# plan "+plan+"\n"+ids().join("\n")+"\n";$("choice").hidden=false;$("text").select();};show();})();';

procedure AddLines(const pText: TStringBuilder; const pClass, pLead: string; const pItems: TArray<string>);
begin
  for var Item in pItems do
    pText.AppendFormat('<p class="%s">%s%s</p>' + LF, [pClass, pLead, HtmlEscape(Item)]);
end;

procedure AddPlace(const pText: TStringBuilder; const pChange: TFontChange; const pNew: string);
begin
  pText.AppendFormat('<div class="place"><label><input type="checkbox" data-id="%s"%s><b>%s</b></label> ', [HtmlEscape(pChange.Id),
    if pChange.Chosen then ' checked' else '', HtmlEscape(pChange.What)]);
  pText.AppendFormat('&#39;%s&#39; &#8594; &#39;%s&#39;', [HtmlEscape(pChange.OldFont), HtmlEscape(pNew)]);
  if pChange.NewSize <> '' then
    pText.AppendFormat(', size %s &#8594; %s', [HtmlEscape(pChange.OldSize), HtmlEscape(pChange.NewSize)]);
  pText.AppendFormat('<p><a href="%s">%s:%d</a></p>' + LF, [RowHref(pChange.FilePath, pChange.Line), HtmlEscape(pChange.FilePath), pChange.Line]);
  if pChange.HeldBack <> '' then
    AddLines(pText, 'warn', 'Not ticked: ', [pChange.HeldBack]);
  AddLines(pText, 'muted', 'also takes the new font: ', pChange.Takes);
  AddLines(pText, 'muted', 'does not take it: ', pChange.Overrides);
  AddLines(pText, 'muted', '', pChange.Notes);
  AddLines(pText, 'warn', 'Warning: ', pChange.Warnings);
  pText.Append('</div>' + LF);
end;

procedure AddProblems(const pText: TStringBuilder; const pHeading: string; const pProblems: TArray<TFontFileProblem>);
begin
  if pProblems = nil then
    Exit;
  pText.AppendFormat('<h2>%s</h2>' + LF, [pHeading]);
  for var Problem in pProblems do
    pText.AppendFormat('<p class="bad">%s: %s</p>' + LF, [HtmlEscape(Problem.FilePath), HtmlEscape(Problem.Why)]);
end;

function FontPlanToHtml(const pPlan: TFontPlan; const pObstacle, pSizeText: string): string;
begin
  var Text:= TStringBuilder.Create;
  try
    var Names:= Format('%s &#8594; %s', [HtmlEscape(string.Join(', ', pPlan.Request.FromFonts)), HtmlEscape(pPlan.Request.ToFont)]);
    Text.Append('<!DOCTYPE html>' + LF + '<html lang="en"><head><meta charset="utf-8"><title>').Append(Names).Append('</title><style>' + LF).Append(PAGE_STYLE);
    Text.AppendFormat('</style></head>' + LF + '<body data-plan="%s"><header><h1>%s</h1><p class="muted">%s: %d places, %d of them ticked. Nothing is written yet.</p>' + LF,
      [HtmlEscape(pPlan.PlanId), Names, HtmlEscape(pPlan.Request.Source), Length(pPlan.Changes), pPlan.ChosenCount]);
    Text.Append('<button type="button" id="go">Replace selected</button><button type="button" id="all">Tick all</button><button type="button" id="none">Tick none</button></header><main>' + LF);
    Text.Append('<div id="choice" hidden><p>Save this text as a file, then run the same command with <code>--select &lt;file&gt; --apply</code> and without <code>--html</code>.</p>' +
      '<textarea id="text" readonly aria-label="Selection file"></textarea></div>' + LF);
    if pObstacle <> '' then
      AddLines(Text, 'bad', 'Cannot be applied as it is: ', [pObstacle]);
    AddLines(Text, 'muted', 'Size: ', [pSizeText]);
    AddLines(Text, 'muted', '', pPlan.Notes);
    AddLines(Text, if pPlan.Visual.NewFindings > 0 then 'warn' else 'muted', 'Form check: ', [if pPlan.Visual.Checked
      then Format('%d text(s) are cut with the new font and are not cut now, in %d form(s) that take it', [pPlan.Visual.NewFindings, pPlan.Visual.Forms])
      else 'not run, ' + pPlan.Visual.Why]);
    Text.Append('<h2>Places</h2>' + LF);
    for var Change in pPlan.Changes do
      AddPlace(Text, Change, pPlan.Request.ToFont);
    AddProblems(Text, 'Cannot be opened for writing', pPlan.HeldFiles);
    AddProblems(Text, 'Cannot be changed safely: untick their places', pPlan.RefusedFiles);
    AddLines(Text, 'bad', 'Could not be read: ', pPlan.Unread);
    Text.AppendFormat('<h2>Cannot decide (%d)</h2><p class="muted">These are never changed. Look at them yourself.</p>' + LF, [Length(pPlan.Undecided)]);
    for var Item in pPlan.Undecided do
      Text.AppendFormat('<p><a href="%s">%s:%d</a> <code>%s</code> <span class="muted">%s</span></p>' + LF, [RowHref(Item.FilePath, Item.Line), HtmlEscape(Item.FilePath), Item.Line,
        HtmlEscape(Item.What), HtmlEscape(Item.Why)]);
    Text.Append('</main><script>' + LF).Append(PAGE_SCRIPT).Append('</script></body></html>' + LF);
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

end.