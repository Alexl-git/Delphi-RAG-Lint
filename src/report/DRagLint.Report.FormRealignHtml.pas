unit DRagLint.Report.FormRealignHtml;

{ drag-lint 2.10 -- Form Check, lane FORM-V14: the plan of `form-realign` as one page: every form before and after, side by side, the
  numbers that change, and what is refused with its reason. The page loads nothing and writes nothing; in a program that can write
  the plan (RAD Studio) it has a button that asks that program to do so. }

interface

uses
  DRagLint.Refactor.FormRealignProject,
  DRagLint.Report.FormSource;

/// <summary>Writes the page.</summary>
/// <param name="pSource">The project or index, for the heading.</param>
/// <param name="pPlans">The plans.</param>
/// <param name="pGaps">Forms that were not read or only partly; named at the top.</param>
/// <returns>A complete page in 7-bit ASCII, with light and dark colours. Its button "Write these changes..." is hidden in a browser and sends
/// {v:1, kind:"realign-forms"} to the viewer elsewhere; the receiver asks the user before it writes.</returns>
function RealignToHtml(const pSource: string; const pPlans: TArray<TRealignFormPlan>; const pGaps: TArray<TFormGap>): string;

implementation

uses
  System.Math,
  System.SysUtils,
  System.Types,
  DRagLint.Charts.Text { RowHref },
  DRagLint.Refactor.FormRealign,
  DRagLint.Site.Html;

const
  LF = #10;
  EDGE = 1;
  { a font height above 0 counts the line, of which the letters are about four fifths; as much of the letters is above the base line }
  LETTER_PARTS = 4;
  LINE_PARTS = 5;
  PAGE_STYLE =
    ':root{color-scheme:light dark;--bg:#f4f6f9;--card:#fff;--ink:#1b2430;--muted:#566274;--line:#d5dbe4;--accent:#1d5fc2;--bad:#b92c3b}' + LF +
    '@media (prefers-color-scheme:dark){:root{--bg:#12161c;--card:#1c232d;--ink:#e5e9ef;--muted:#a0acbb;--line:#364150;--accent:#82b1ff;--bad:#ff8b95}}' + LF +
    '*{box-sizing:border-box}body{margin:0;padding:12px 20px 40px;background:var(--bg);color:var(--ink);font:14px/1.45 "Segoe UI",system-ui,sans-serif}' + LF +
    'h1{font-size:19px;margin:0}h2{font-size:16px;margin:24px 0 4px;overflow-wrap:anywhere}p{margin:4px 0}.muted{color:var(--muted)}.bad{color:var(--bad)}a{color:var(--accent)}' + LF +
    '.pair{display:flex;flex-wrap:wrap;gap:16px}figure{margin:6px 0;max-width:100%;overflow:auto;background:var(--card);border:1px solid var(--line);padding:8px}' +
    'figcaption{color:var(--muted)}.wide{overflow-x:auto}table{border-collapse:collapse;margin:6px 0}td,th{border:1px solid var(--line);padding:2px 8px;text-align:left}' + LF +
    { the form itself has the colours of a classic window in both themes }
    'svg[role=img]{background:#f0f0f0}.form{fill:#f0f0f0}.frame{fill:none;stroke:#a0a0a0}.label{fill:none}.button{fill:#e1e1e1;stroke:#8a8a8a}.check{fill:none}.field{fill:#fff;stroke:#7a7a7a}' +
    'button{font:inherit;padding:4px 14px;margin:8px 0;border:1px solid var(--accent);border-radius:4px;background:var(--card);color:var(--accent);cursor:pointer}[hidden]{display:none}' + LF +
    'svg text{fill:#000;white-space:pre}.changed{fill:#1d5fc2;fill-opacity:.1;stroke:#1d5fc2;stroke-width:1.5}';
  WRITE_BUTTON = '<button id="write" hidden>Write these changes...</button>' + LF +
    '<script>const host=window.chrome&&window.chrome.webview,go=document.getElementById("write");if(host){go.hidden=false;' +
    'go.onclick=()=>host.postMessage({v:1,kind:"realign-forms"});}</script>' + LF;

procedure AddText(const pText: TStringBuilder; const pShape: TRealignShape);
begin
  if (pShape.Text = '') or pShape.TextBox.IsEmpty then
    Exit;
  { SVG draws no more than the size of the inner picture: the text is cut where the control cuts it }
  pText.AppendFormat('<svg x="%d" y="%d" width="%d" height="%d">', [pShape.Box.Left, pShape.Box.Top, pShape.Box.Width, pShape.Box.Height]);
  var Shown:= pShape.Text.Replace('&&', #1).Replace('&', '').Replace(#1, '&').Replace(#13#10, ' ').Replace(#10, ' ').Replace(#13, ' ');
  var Size:= if pShape.Font.Height < 0 then -pShape.Font.Height else Max(1, pShape.Font.Height * LETTER_PARTS div LINE_PARTS);
  { one line gets exactly the measured width; the lines of a wrapped text are not known here and are written as one block }
  var OneLine: Boolean:= pShape.TextBox.Height < 2 * Size;
  if OneLine then
    pText.AppendFormat('<text x="%d" y="%d" font-family="%s" font-size="%d"%s%s textLength="%d" lengthAdjust="spacingAndGlyphs">%s</text>', [pShape.TextBox.Left - pShape.Box.Left,
      pShape.TextBox.Top - pShape.Box.Top + (pShape.TextBox.Height + Size) div 2 - Size div LINE_PARTS, HtmlEscape(pShape.Font.Name), Size,
      if pShape.Font.Bold then ' font-weight="bold"' else '', if pShape.Font.Italic then ' font-style="italic"' else '', pShape.TextBox.Width, HtmlEscape(Shown)])
  else
    pText.AppendFormat('<foreignObject x="%d" y="%d" width="%d" height="%d"><div xmlns="http://www.w3.org/1999/xhtml" style="font:%s%s%dpx/%s ''%s'';color:#000">%s</div></foreignObject>',
      [pShape.TextBox.Left - pShape.Box.Left, pShape.TextBox.Top - pShape.Box.Top, Max(pShape.TextBox.Width, pShape.Box.Width) + 2, pShape.TextBox.Height,
      if pShape.Font.Italic then 'italic ' else '', if pShape.Font.Bold then 'bold ' else '', Size, 'normal', HtmlEscape(pShape.Font.Name), HtmlEscape(Shown)]);
  pText.Append('</svg>' + LF);
end;

procedure AddPicture(const pText: TStringBuilder; const pTitle: string; const pPicture: TRealignPicture);
begin
  var Whole:= TRect.Empty;
  for var Shape in pPicture do
    Whole:= if Whole.IsEmpty then Shape.Box else TRect.Union(Whole, Shape.Box);
  if (pPicture <> nil) and (pPicture[0].Key = '') then
    Whole:= pPicture[0].Box; { what lies outside the form is not seen }
  pText.AppendFormat('<figure><figcaption>%s</figcaption><svg role="img" aria-label="%s" width="%d" height="%d" viewBox="%d %d %d %d">' + LF, [pTitle, pTitle, Whole.Width + 2 * EDGE,
    Whole.Height + 2 * EDGE, Whole.Left - EDGE, Whole.Top - EDGE, Whole.Width + 2 * EDGE, Whole.Height + 2 * EDGE]);
  for var Shape in pPicture do
  begin
    pText.AppendFormat('<rect class="%s" x="%d" y="%d" width="%d" height="%d"><title>%s</title></rect>' + LF, [Shape.Look, Shape.Box.Left, Shape.Box.Top, Shape.Box.Width,
      Shape.Box.Height, HtmlEscape(Shape.Key)]);
    AddText(pText, Shape);
    if Shape.Changed and (Shape.Key <> '') then
      pText.AppendFormat('<rect class="changed" x="%d" y="%d" width="%d" height="%d"/>' + LF, [Shape.Box.Left, Shape.Box.Top, Shape.Box.Width, Shape.Box.Height]);
  end;
  pText.Append('</svg></figure>' + LF);
end;

procedure AddItems(const pText: TStringBuilder; const pPlan: TRealignPlan);
begin
  for var Item in pPlan.Items do
  begin
    pText.AppendFormat('<p><a href="%s">%s</a> <span class="muted">%s</span>: %s. ', [RowHref(pPlan.Path, Item.Line), HtmlEscape(Item.Key), Item.Rule, HtmlEscape(Item.Text)]);
    if Item.Refusal.Refused then
      pText.AppendFormat('<span class="bad">Not repaired: %s.</span></p>' + LF, [HtmlEscape(Item.Refusal.Text)])
    else
      pText.Append('Repaired.</p>' + LF);
  end;
  if pPlan.Scaled.Line > 0 then
    pText.Append('<p>The form gets <code>Scaled = False</code>.</p>' + LF);
  if pPlan.Changes = nil then
    Exit;
  pText.Append('<details><summary>').Append(Length(pPlan.Changes)).Append(if Length(pPlan.Changes) = 1 then ' number changes' else ' numbers change').Append('</summary><div class="wide"><table><tr><th>Property</th><th>Old</th><th>New</th></tr>' + LF);
  for var Change in pPlan.Changes do
    pText.AppendFormat('<tr><td>%s.%s</td><td>%d</td><td>%d</td></tr>' + LF, [HtmlEscape(if Change.Key = '' then 'form' else Change.Key), HtmlEscape(Change.Prop), Change.OldValue,
      Change.NewValue]);
  pText.Append('</table></div></details>' + LF);
end;

function RealignToHtml(const pSource: string; const pPlans: TArray<TRealignFormPlan>; const pGaps: TArray<TFormGap>): string;
begin
  var Text:= TStringBuilder.Create;
  try
    var Findings:= 0;
    var Repaired:= 0;
    var Changes:= 0;
    for var Item in pPlans do
    begin
      Inc(Findings, Length(Item.Plan.Items));
      Inc(Repaired, Item.Plan.Repaired);
      Inc(Changes, Length(Item.Plan.Changes));
    end;
    Text.Append('<!DOCTYPE html>' + LF + '<html lang="en"><head><meta charset="utf-8"><title>Realign forms</title><style>' + LF).Append(PAGE_STYLE);
    Text.AppendFormat('</style></head>' + LF + '<body><h1>Realign forms</h1><p class="muted">%s: %d findings in %d forms, %d can be repaired. Counted are the rules %s (only buttons at the border of a window); Form Check has more rules, their findings are not repaired here. A preview: nothing is written. ' +
      'Blue: what changes. Texts that code sets are not drawn; a height that the form file does not store is drawn as the usual one.</p>' + LF, [HtmlEscape(pSource), Findings, Length(pPlans), Repaired, string.Join(', ', RealignRules)]);
    for var Gap in pGaps do
      Text.AppendFormat('<p class="bad">%s: %s</p>' + LF, [HtmlEscape(Gap.Path), HtmlEscape((if Gap.Partly then '' else 'not read: ') + Gap.Reason)]);
    if Changes > 0 then
      Text.Append(WRITE_BUTTON);
    for var Item in pPlans do
    begin
      Text.AppendFormat('<h2>%s</h2>' + LF, [HtmlEscape(Item.Plan.Path)]);
      AddItems(Text, Item.Plan);
      Text.Append('<div class="pair">' + LF);
      AddPicture(Text, 'before', Item.Before);
      if Item.Plan.Writes then
        AddPicture(Text, 'after', Item.After);
      Text.Append('</div>' + LF);
    end;
    Text.Append('</body></html>' + LF);
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

end.