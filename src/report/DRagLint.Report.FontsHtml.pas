unit DRagLint.Report.FontsHtml;

{ drag-lint 2.7 -- lane FONTS27: the page of `font-report --html`. Pure: the report in, one HTML text out. Lists that open and
  close need no script; the script switches the view, filters, swaps the link target for another editor, and tells the program that
  shows the page which font to replace (`v` is the bridge version of DragLint.Plugin.ChartHost). }

interface

uses
  DRagLint.Report.Fonts;

/// <summary>The page as one HTML document.</summary>
/// <param name="pReport">The report.</param>
/// <returns>7-bit text; style and script are inside and nothing is fetched. It follows the light or dark setting of the reader.</returns>
/// <remarks>Each place is a draglint:// link whose text is the path below the project folder and the line.</remarks>
function FontReportHtml(const pReport: TFontReport): string;

implementation

uses
  System.SysUtils
, System.StrUtils
, System.RegularExpressions
, DRagLint.Charts.Text
, DRagLint.Site.Html
  ;

const
  LF = #10;
  { a name with other characters is shown without its sample: it would have to be escaped for CSS }
  PLAIN_NAME = '^[A-Za-z0-9 ._-]+$';

  PAGE_STYLE =
    ':root{color-scheme:light dark;--bg:#f4f6f9;--card:#fff;--ink:#1b2430;--muted:#566274;--line:#d5dbe4;--soft:#e9edf3;--accent:#1d5fc2;--onaccent:#fff;--warn:#985000;--bad:#b92c3b}' + LF +
    '@media (prefers-color-scheme:dark){:root{--bg:#12161c;--card:#1c232d;--ink:#e5e9ef;--muted:#a0acbb;--line:#364150;--soft:#222a35;--accent:#82b1ff;--onaccent:#0d1726;--warn:#eeb062;--bad:#ff8b95}}' + LF +
    '*{box-sizing:border-box}[hidden]{display:none!important}' + LF +
    'body{margin:0;background:var(--bg);color:var(--ink);font:14px/1.45 "Segoe UI",system-ui,sans-serif}' + LF +
    'h1{font-size:19px;margin:0;line-height:1.2}h2{font-size:17px;margin:0 0 6px}p{margin:4px 0}.muted{color:var(--muted)}' + LF +
    'a{color:var(--accent);text-decoration:none}a:hover{text-decoration:underline}:focus-visible{outline:2px solid var(--accent);outline-offset:2px}' + LF +
    'button,select,input{font:inherit;color:inherit}' + LF +
    'header{display:flex;flex-wrap:wrap;align-items:center;gap:8px 20px;padding:10px 20px;background:var(--card);border-bottom:1px solid var(--line)}' + LF +
    '#tools{display:none;flex:1;flex-wrap:wrap;align-items:center;gap:8px 20px;justify-content:flex-end}.js #tools{display:flex}' + LF +
    '#tabs{display:flex;border:1px solid var(--line);border-radius:6px;overflow:hidden}#tabs button{padding:5px 14px;border:0;background:none;cursor:pointer}' +
    '#tabs button[aria-pressed=true]{background:var(--accent);color:var(--onaccent);font-weight:600}' + LF +
    '#find,#editor{padding:6px 10px;border:1px solid var(--line);border-radius:6px;background:var(--bg)}#find{width:260px}' + LF +
    'main{max-width:1500px;margin:0 auto;padding:14px 20px}section{margin-bottom:28px}' + LF +
    'details{background:var(--card);border:1px solid var(--line);border-radius:8px;margin:6px 0;padding:0 14px}details details{border:0;border-top:1px solid var(--soft);border-radius:0;padding:0 0 0 8px;margin:0}' + LF +
    'summary{cursor:pointer;padding:8px 0;overflow-wrap:anywhere}summary b{font-size:15px}.n{color:var(--muted);margin-left:10px;font-variant-numeric:tabular-nums}' + LF +
    '.sample{margin-left:14px;font-size:17px}.tag{font-size:12px;border:1px solid;border-radius:4px;padding:0 6px;margin-left:8px;color:var(--muted)}.tag.bad{color:var(--bad)}.tag.warn{color:var(--warn)}' + LF +
    '.wide{overflow-x:auto;margin:0 0 10px}table{border-collapse:collapse;font-size:13px}th{text-align:left;color:var(--muted);font-weight:600}th,td{padding:3px 16px 3px 0;vertical-align:top;border-bottom:1px solid var(--soft)}' + LF +
    'td.num{text-align:right;font-variant-numeric:tabular-nums}.swap{padding:4px 12px;margin:0 0 8px;border:1px solid var(--line);border-radius:6px;background:var(--bg);cursor:pointer}';

  PAGE_SCRIPT =
    '(()=>{const $=i=>document.getElementById(i),tabs=[...document.querySelectorAll("#tabs button")],find=$("find"),editor=$("editor");' + LF +
    'const show=id=>tabs.forEach(t=>{const on=t.dataset.v===id;t.setAttribute("aria-pressed",on);$(t.dataset.v).hidden=!on;});' + LF +
    'tabs.forEach(t=>t.onclick=()=>show(t.dataset.v));show("fonts");' + LF +
    'find.oninput=()=>{const q=find.value.trim().toLowerCase();document.querySelectorAll("[data-k]").forEach(e=>{e.hidden=q!==""&&!e.dataset.k.includes(q);});};' + LF +
    'const links=[...document.querySelectorAll("a.src")];links.forEach(a=>{a.dataset.h=a.getAttribute("href");});' + LF +
    'const place=()=>links.forEach(a=>{const u=new URL(a.dataset.h).searchParams;a.href=editor.value==="vscode"?"vscode://file/"+encodeURI(u.get("file").replace(/\\/g,"/"))+":"+u.get("line"):a.dataset.h;});' + LF +
    'try{if(localStorage.getItem("drag-lint-editor")==="VS Code"){editor.value="vscode";place();}}catch(e){}' + LF +
    'const host=window.chrome&&window.chrome.webview;if(host)document.querySelectorAll("button.swap").forEach(b=>{b.hidden=false;b.onclick=()=>host.postMessage({v:1,kind:"choose-font",font:b.dataset.f});});' + LF +
    'editor.onchange=()=>{place();try{localStorage.setItem("drag-lint-editor",editor.selectedOptions[0].text);}catch(e){}};' + LF +
    'document.querySelectorAll("a.font").forEach(a=>a.onclick=e=>{e.preventDefault();find.value="";find.oninput();show("fonts");const d=$(a.hash.slice(1));d.open=true;d.scrollIntoView();});' + LF +
    '})();';

type
  TFontPage = class  // dl:ok high-response@9db3 -- 2026-12-24 FONTS27: writes one page; its methods are short and private
  private
    FReport: TFontReport;
    FFolder: string;
    FText: TStringBuilder;
    class function Counted(pCount: Integer; const pOne, pMany: string): string;
    function ShortPath(const pPath: string): string;
    function PlaceLink(const pPlace: TFontPlace): string;
    function ListedNos(const pKinds: array of TFontPlaceKind): TArray<Integer>;
    procedure AddTable(const pNos: TArray<Integer>; pWithUnit, pWithText: Boolean);
    procedure AddSizes(const pFont: TFontRow);
    procedure AddFont(pNo: Integer);
    procedure AddHeader;
    procedure AddFonts;
    procedure AddUnits;
    procedure AddNotKnown;
    procedure AddNotes;
  public
    constructor Create(const pReport: TFontReport);
    destructor Destroy; override;
    function Build: string;
  end;

constructor TFontPage.Create(const pReport: TFontReport);
begin
  inherited Create;
  FReport:= pReport;
  FFolder:= IncludeTrailingPathDelimiter(if DirectoryExists(pReport.Source) then pReport.Source else ExtractFileDir(pReport.Source));
  FText:= TStringBuilder.Create;
end;

destructor TFontPage.Destroy;
begin
  FText.Free;
  inherited;
end;

class function TFontPage.Counted(pCount: Integer; const pOne, pMany: string): string;
begin
  Result:= Format('%d %s', [pCount, if pCount = 1 then pOne else pMany]);
end;

function TFontPage.ShortPath(const pPath: string): string;
begin
  Result:= if StartsText(FFolder, pPath) then pPath.Substring(FFolder.Length) else pPath;
end;

function TFontPage.PlaceLink(const pPlace: TFontPlace): string;
begin
  Result:= Format('<a class="src" href="%s">%s:%d</a>', [RowHref(pPlace.FilePath, pPlace.Line), HtmlEscape(ShortPath(pPlace.FilePath)), pPlace.Line]);
  if pPlace.Source = fsoDfmBinary then
    Result:= Result + ' <span class="tag">binary form, line of its text</span>';
end;

function TFontPage.ListedNos(const pKinds: array of TFontPlaceKind): TArray<Integer>;
begin
  Result:= nil;
  for var I:= 0 to High(FReport.Places) do
    for var Kind in pKinds do
      if FReport.Places[I].Kind = Kind then
        Result:= Result + [I];
end;

procedure TFontPage.AddTable(const pNos: TArray<Integer>; pWithUnit, pWithText: Boolean);
begin
  FText.Append('<div class="wide"><table><tr><th>Place</th>').Append(if pWithUnit then '<th>Unit</th>' else '')
    .Append('<th>Component</th><th>Property</th>').Append(if pWithText then '<th>Set to</th>' else '<th>Size</th><th>Style</th><th>Charset</th>').Append('</tr>' + LF);
  for var No in pNos do
  begin
    var Place:= FReport.Places[No];
    FText.Append('<tr><td>').Append(PlaceLink(Place)).Append('</td>');
    if pWithUnit then
      FText.Append('<td>').Append(HtmlEscape(Place.UnitName)).Append('</td>');
    FText.AppendFormat('<td>%s</td><td>%s</td>', [HtmlEscape(Place.Component), HtmlEscape(Place.Prop)]);
    if pWithText then
      FText.AppendFormat('<td>%s</td>', [HtmlEscape(Place.Text)])
    else
      FText.AppendFormat('<td class="num">%s</td><td>%s</td><td>%s</td>', [HtmlEscape(Place.Size), HtmlEscape(Place.Style), HtmlEscape(Place.Charset)]);
    FText.Append('</tr>' + LF);
  end;
  FText.Append('</table></div>' + LF);
end;

procedure TFontPage.AddSizes(const pFont: TFontRow);
const
  NOT_SET = 'not set here';
begin
  FText.Append('<details><summary>Sizes and styles<span class="n">').Append(Length(pFont.Sizes)).Append('</span></summary><div class="wide"><table>' +
    '<tr><th>Size</th><th>Style</th><th>Places</th></tr>');
  for var Row in pFont.Sizes do
    FText.AppendFormat('<tr><td class="num">%s</td><td>%s</td><td class="num">%d</td></tr>', [HtmlEscape(if Row.Size = '' then NOT_SET else Row.Size),
      HtmlEscape(if Row.Style = '' then NOT_SET else Row.Style), Row.Places]);
  FText.Append('</table></div></details>' + LF);
end;

procedure TFontPage.AddFont(pNo: Integer);
begin
  var Font:= FReport.Fonts[pNo];
  FText.AppendFormat('<details id="f%d" data-k="%s"><summary><b>%s</b><span class="n">%s, %s</span>', [pNo, HtmlEscape(AnsiLowerCase(Font.Name)), HtmlEscape(Font.Name),
    Counted(Font.Units, 'unit', 'units'), Counted(Length(Font.PlaceNos), 'place', 'places')]);
  FText.AppendFormat('<span class="tag">%s</span>', [HtmlEscape(Font.Origin)]);
  if not Font.Installed then
    FText.AppendFormat('<span class="tag bad">%s</span>', [if Font.Substitute = '' then 'not installed on this machine' else
      'not installed; Windows shows ' + HtmlEscape(Font.Substitute)])
  else if TRegEx.IsMatch(Font.Name, PLAIN_NAME) then
    FText.AppendFormat('<span class="sample" style="font-family:''%s''">AaBbCc 0123</span>', [Font.Name]);
  if Length(Font.Alike) > 0 then
    FText.AppendFormat('<span class="tag warn">same as %s but for case or spaces</span>', [HtmlEscape(string.Join(', ', Font.Alike))]);
  if Length(Font.PlaceNos) = 1 then
    FText.Append('<span class="tag">one place only</span>');
  FText.Append('</summary>' + LF);
  { shown only where a program behind the page can answer: RAD Studio and the DL Console }
  FText.AppendFormat('<button type="button" class="swap" data-f="%s" hidden>Replace this font...</button>' + LF, [HtmlEscape(Font.Name)]);
  AddSizes(Font);
  { the places are sorted by unit: each run is one unit }
  var First:= 0;
  while First <= High(Font.PlaceNos) do
  begin
    var Base:= ChangeFileExt(FReport.Places[Font.PlaceNos[First]].FilePath, '');
    var Next:= First + 1;
    while (Next <= High(Font.PlaceNos)) and SameText(ChangeFileExt(FReport.Places[Font.PlaceNos[Next]].FilePath, ''), Base) do
      Inc(Next);
    FText.AppendFormat('<details><summary>%s<span class="n">%s</span></summary>' + LF, [HtmlEscape(FReport.Places[Font.PlaceNos[First]].UnitName),
      Counted(Next - First, 'place', 'places')]);
    AddTable(Copy(Font.PlaceNos, First, Next - First), False, False);
    FText.Append('</details>' + LF);
    First:= Next;
  end;
  FText.Append('</details>' + LF);
end;

procedure TFontPage.AddHeader;
begin
  var Unknown:= FReport.CountOf(fpkComputed) + FReport.CountOf(fpkCopied) + FReport.CountOf(fpkNoName);
  FText.AppendFormat('<header><div><h1>Fonts of %s</h1><p class="muted">%s in %s of %s; %s without a known font</p></div>' + LF,
    [HtmlEscape(ExtractFileName(ExcludeTrailingPathDelimiter(FReport.Source))), Counted(Length(FReport.Fonts), 'font', 'fonts'),
    Counted(FReport.CountOf(fpkNamed), 'place', 'places'), Counted(Length(FReport.Units), 'unit', 'units'), Counted(Unknown, 'place', 'places')]);
  FText.Append('<div id="tools"><div id="tabs" role="group" aria-label="Views"><button type="button" data-v="fonts">Fonts</button>' +
    '<button type="button" data-v="units">Units</button><button type="button" data-v="unknown">Not known</button></div>' + LF +
    '<input id="find" type="search" aria-label="Filter by font or unit" placeholder="Filter by font or unit">' + LF +
    '<label class="muted">Open source in <select id="editor"><option value="ide">RAD Studio</option><option value="vscode">VS Code</option></select></label></div></header>' + LF);
end;

procedure TFontPage.AddFonts;
begin
  FText.Append('<section id="fonts"><h2>Fonts</h2><p class="muted">Select a font to see its units, and a unit to see its places. ' +
    'Only places that set a font are counted; a control that takes the font of its parent (ParentFont) or of its ancestor form is not one.</p>' + LF);
  for var I:= 0 to High(FReport.Fonts) do
    AddFont(I);
  FText.Append('</section>' + LF);
end;

procedure TFontPage.AddUnits;
begin
  FText.Append('<section id="units"><h2>Units</h2>' + LF + '<div class="wide"><table><tr><th>Unit</th><th>Fonts (places)</th></tr>' + LF);
  for var Row in FReport.Units do
  begin
    var Names:= '';
    var Links:= '';
    for var Use in Row.Fonts do
    begin
      Names:= Names + ' ' + Use.Name;  // dl:ok concat-in-loop@6d99 -- 2026-12-24 FONTS27: the few fonts of one unit
      for var I:= 0 to High(FReport.Fonts) do
        if FReport.Fonts[I].Name = Use.Name then
          Links:= Links + Format('%s<a class="font" href="#f%d">%s</a> (%d)', [if Links = '' then '' else ', ', I, HtmlEscape(Use.Name), Use.Places]);  // dl:ok concat-in-loop@00e2 -- 2026-12-24 FONTS27: the few fonts of one unit
    end;
    FText.AppendFormat('<tr data-k="%s"><td title="%s">%s</td><td>', [HtmlEscape(AnsiLowerCase(Row.UnitName + Names)), HtmlEscape(Row.BasePath), HtmlEscape(Row.UnitName)])
      .Append(Links).Append('</td></tr>' + LF);
  end;
  FText.Append('</table></div></section>' + LF);
end;

procedure TFontPage.AddNotKnown;

  procedure Part(const pTitle, pNote: string; const pNos: TArray<Integer>; pWithText: Boolean);
  begin
    if Length(pNos) = 0 then
      Exit;
    FText.AppendFormat('<details open><summary><b>%s</b><span class="n">%s</span></summary><p class="muted">%s</p>' + LF,
      [pTitle, Counted(Length(pNos), 'place', 'places'), pNote]);
    AddTable(pNos, True, pWithText);
    FText.Append('</details>' + LF);
  end;

begin
  FText.Append('<section id="unknown"><h2>Places whose font is not known</h2>' + LF);
  Part('Computed', 'The code works the font out while the program runs.', ListedNos([fpkComputed]), True);
  Part('Copied', 'The code takes the font from another font.', ListedNos([fpkCopied]), True);
  Part('No name', 'The form changes only the size, the style or the charset; the name comes from the ancestor form.', ListedNos([fpkNoName]), False);
  FText.Append('</section>' + LF);
end;

procedure TFontPage.AddNotes;
begin
  FText.AppendFormat('<section><p class="muted">Read: %s and %s (%d binary) of %s. Installed or not is about the machine that made this page. ' +
    'drag-lint does not know the licence of a font.</p>' + LF, [Counted(FReport.UnitsRead, 'code file', 'code files'),
    Counted(FReport.FormsRead, 'form', 'forms'), FReport.BinaryForms, HtmlEscape(FReport.Source)]);
  for var Problem in FReport.Problems do
    FText.Append('<p>Could not be read: ').Append(HtmlEscape(Problem)).Append('</p>' + LF);
  FText.Append('</section>' + LF);
end;

function TFontPage.Build: string;
begin
  FText.Append('<!DOCTYPE html>' + LF + '<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">' + LF);
  FText.Append('<meta http-equiv="Content-Security-Policy" content="default-src ''none''; style-src ''unsafe-inline''; script-src ''unsafe-inline''">' + LF);
  FText.Append('<title>').Append(HtmlEscape(ExtractFileName(ExcludeTrailingPathDelimiter(FReport.Source)))).Append(' - fonts</title>' + LF + '<style>' + LF + PAGE_STYLE + LF + '</style>' + LF);
  FText.Append('<script>document.documentElement.className="js"</script></head>' + LF + '<body>' + LF);
  AddHeader;
  FText.Append('<main>' + LF);
  AddFonts;
  AddUnits;
  AddNotKnown;
  AddNotes;
  FText.Append('</main>' + LF + '<script>' + LF + PAGE_SCRIPT + LF + '</script>' + LF + '</body></html>' + LF);
  Result:= FText.ToString;
end;

function FontReportHtml(const pReport: TFontReport): string;
begin
  var Page:= TFontPage.Create(pReport);
  try
    Result:= Page.Build;
  finally
    Page.Free;
  end;
end;

end.