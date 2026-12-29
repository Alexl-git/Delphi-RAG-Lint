unit DRagLint.Report.ComponentsHtml;

{ drag-lint 2.11 -- lane CENSUS311: the page of `component-report --html`. Pure: the counted classes in, one HTML text out. Lists that
  open and close need no script; the script switches the view, filters, and swaps the link target for another editor. }

interface

uses
  DRagLint.Report.ComponentCode,
  DRagLint.Report.ComponentFit, // dl:unit DRagLint.Report.ComponentFit accepted -- the names of the results travel with the check that gives them
  DRagLint.Report.Components,
  DRagLint.Report.ComponentTable;

type
  /// <summary>What the page shows.</summary>
  TComponentPageData = record
    /// <summary>The project file, the folder or the index that was read.</summary>
    Source: string;
    /// <summary>The form files.</summary>
    Forms: TComponentForms;
    /// <summary>The code side; empty without a project index.</summary>
    Code: TComponentCode;
    /// <summary>The classes, in the order of the page.</summary>
    Classes: TArray<TCensusClass>;
    /// <summary>The class of --fit; '' = no such view.</summary>
    Target: string;
    /// <summary>The result of --fit.</summary>
    Fits: TArray<TClassFit>;
    /// <summary>What the run could not find out, one sentence each.</summary>
    NotKnown: TArray<string>;
    /// <summary>True to list the places of each property too; the components of a class are always listed.</summary>
    AllPlaces: Boolean;
  end;

/// <summary>The page as one HTML document.</summary>
/// <param name="pData">What was counted.</param>
/// <returns>7-bit text; style and script are inside and nothing is fetched. It follows the light or dark setting of the reader.</returns>
/// <remarks>Each component is a draglint:// link to its line in the form file.</remarks>
function ComponentReportHtml(const pData: TComponentPageData): string;

implementation

uses
  System.SysUtils
, System.StrUtils
, System.Generics.Collections
, DRagLint.Charts.Text
, DRagLint.Site.Html
  ;

const
  LF = #10;
  NOT_KNOWN = 'not known';
  MOST_VALUES = 20; { values of a property }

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
    '#tabs{display:flex;flex-wrap:wrap;border:1px solid var(--line);border-radius:6px;overflow:hidden}#tabs button{padding:5px 14px;border:0;background:none;cursor:pointer}' +
    '#tabs button[aria-pressed=true]{background:var(--accent);color:var(--onaccent);font-weight:600}' + LF +
    '#find,#editor{padding:6px 10px;border:1px solid var(--line);border-radius:6px;background:var(--bg)}#find{width:260px}' + LF +
    'main{max-width:1500px;margin:0 auto;padding:14px 20px}section{margin-bottom:28px}' + LF +
    'details{background:var(--card);border:1px solid var(--line);border-radius:8px;margin:6px 0;padding:0 14px}' + LF +
    'summary{cursor:pointer;padding:8px 0;overflow-wrap:anywhere}summary b{font-size:15px}.n{color:var(--muted);margin-left:10px;font-variant-numeric:tabular-nums}' + LF +
    '.tag{font-size:12px;border:1px solid;border-radius:4px;padding:0 6px;margin-left:8px;color:var(--muted)}.bad{color:var(--bad)}.warn{color:var(--warn)}' + LF +
    '.wide{overflow-x:auto;margin:0 0 12px}table{border-collapse:collapse;font-size:13px}th{text-align:left;color:var(--muted);font-weight:600}th,td{padding:3px 16px 3px 0;vertical-align:top;border-bottom:1px solid var(--soft)}' + LF +
    'th.num,td.num{text-align:right;font-variant-numeric:tabular-nums}td.links a{display:inline-block;margin-right:12px}td.values{max-width:620px;overflow-wrap:anywhere}';

  PAGE_SCRIPT =
    '(()=>{const $=i=>document.getElementById(i),tabs=[...document.querySelectorAll("#tabs button")],find=$("find"),editor=$("editor");' + LF +
    'const show=id=>tabs.forEach(t=>{const on=t.dataset.v===id;t.setAttribute("aria-pressed",on);$(t.dataset.v).hidden=!on;});' + LF +
    'tabs.forEach(t=>t.onclick=()=>show(t.dataset.v));show(tabs[0].dataset.v);' + LF +
    'find.oninput=()=>{const q=find.value.trim().toLowerCase();document.querySelectorAll("[data-k]").forEach(e=>{e.hidden=q!==""&&!e.dataset.k.includes(q);});};' + LF +
    'const links=[...document.querySelectorAll("a.src")];links.forEach(a=>{a.dataset.h=a.getAttribute("href");});' + LF +
    'const place=()=>links.forEach(a=>{const u=new URL(a.dataset.h).searchParams;a.href=editor.value==="vscode"?"vscode://file/"+encodeURI(u.get("file").replace(/\\/g,"/"))+":"+u.get("line"):a.dataset.h;});' + LF +
    'try{if(localStorage.getItem("drag-lint-editor")==="VS Code"){editor.value="vscode";place();}}catch(e){}' + LF +
    'editor.onchange=()=>{place();try{localStorage.setItem("drag-lint-editor",editor.selectedOptions[0].text);}catch(e){}};' + LF +
    'document.querySelectorAll("a.lib").forEach(a=>a.onclick=e=>{e.preventDefault();find.value=a.textContent;find.oninput();show("classes");});' + LF +
    '})();';

type
  { One library: its classes and components. }
  TLibraryRow = record
    Name: string;
    Classes: Integer;
    Components: Integer;
  end;

  TComponentPage = class
  private
    FData: TComponentPageData;
    FFolder: string;
    FBinary: TDictionary<string, Boolean>; { binary form files, lower case }
    FText: TStringBuilder;
    class function Counted(pCount: Integer; const pOne, pMany: string): string;
    function ShortPath(const pPath: string): string;
    class function Link(const pFile: string; pLine: Integer; const pText: string): string;
    class function PlaceText(const pPlace: TCensusPlace): string;
    function Libraries: TArray<TLibraryRow>;
    procedure AddProps(const pTitle: string; const pRow: TCensusClass; pEvents: Boolean);
    procedure AddWhere(const pRow: TCensusClass);
    procedure AddClass(const pRow: TCensusClass);
    procedure AddHeader;
    procedure AddClasses;
    procedure AddLibraries;
    procedure AddFits;
    procedure AddUnits;
    procedure AddNotKnown;
  public
    constructor Create(const pData: TComponentPageData);
    destructor Destroy; override;
    function Build: string;
  end;

constructor TComponentPage.Create(const pData: TComponentPageData);
begin
  inherited Create;
  FData:= pData;
  FFolder:= IncludeTrailingPathDelimiter(if DirectoryExists(pData.Source) then pData.Source else ExtractFileDir(pData.Source));
  FText:= TStringBuilder.Create;
  FBinary:= TDictionary<string, Boolean>.Create;
  for var Form in pData.Forms.Forms do
    if Form.Binary then
      FBinary.AddOrSetValue(AnsiLowerCase(Form.FilePath), True);
end;

destructor TComponentPage.Destroy;
begin
  FBinary.Free;
  FText.Free;
  inherited;
end;

class function TComponentPage.Counted(pCount: Integer; const pOne, pMany: string): string;
begin
  Result:= Format('%d %s', [pCount, if pCount = 1 then pOne else pMany]);
end;

function TComponentPage.ShortPath(const pPath: string): string;
begin
  Result:= if StartsText(FFolder, pPath) then pPath.Substring(FFolder.Length) else pPath;
end;

class function TComponentPage.Link(const pFile: string; pLine: Integer; const pText: string): string;
begin
  Result:= Format('<a class="src" href="%s">%s:%d</a>', [RowHref(pFile, pLine), HtmlEscape(pText), pLine]);
end;

{ The text of a link in the row of its file: the component, or what the code does. }
class function TComponentPage.PlaceText(const pPlace: TCensusPlace): string;
begin
  Result:= if pPlace.Component <> '' then pPlace.Component else pPlace.Kind;
  if pPlace.Handler <> '' then
    Result:= Result + ' = ' + pPlace.Handler;
  if pPlace.Kind = 'inherited' then
    Result:= Result + ' (inherited)';
end;

function TComponentPage.Libraries: TArray<TLibraryRow>;
begin
  Result:= nil;
  for var Row in FData.Classes do
  begin
    var Name:= if Row.Origin.Library_ = '' then NOT_KNOWN else Row.Origin.Library_;
    var At:= 0;
    while (At <= High(Result)) and not SameText(Result[At].Name, Name) do
      Inc(At);
    if At > High(Result) then
    begin
      SetLength(Result, At + 1);
      Result[At].Name:= Name;
    end;
    Inc(Result[At].Classes);
    Inc(Result[At].Components, Row.Components);
  end;
end;

procedure TComponentPage.AddProps(const pTitle: string; const pRow: TCensusClass; pEvents: Boolean);
begin
  var Open:= False;
  for var Prop in pRow.Props do
  begin
    if Prop.IsEvent <> pEvents then
      Continue;
    if not Open then
      FText.AppendFormat('<div class="wide"><table><tr><th>%s</th><th class="num">Components</th>%s<th class="num">Set in code</th><th class="num">Read in code</th>%s</tr>' + LF,
        [pTitle, if pEvents then '' else '<th>Values in the form files</th>', if FData.AllPlaces then '<th>Places</th>' else '']);
    Open:= True;
    FText.AppendFormat('<tr><td>%s</td><td class="num">%d</td>%s<td class="num">%d</td><td class="num">%d</td>', [HtmlEscape(Prop.Path), Prop.Components,
      if pEvents then '' else '<td class="values">' + HtmlEscape(ValuesText(Prop, MOST_VALUES)) + '</td>', Prop.CodeSets, Prop.CodeReads]);
    if FData.AllPlaces then
    begin
      FText.Append('<td class="links">');
      for var Place in Prop.Places do
        FText.Append(Link(Place.FilePath, Place.Line, ShortPath(Place.FilePath) + ' ' + PlaceText(Place))).Append(' ');
      FText.Append('</td>');
    end;
    FText.Append('</tr>' + LF);
  end;
  if Open then
    FText.Append('</table></div>' + LF);
end;

{ One row per file; the places of a class are sorted by file. }
procedure TComponentPage.AddWhere(const pRow: TCensusClass);
begin
  if Length(pRow.Places) = 0 then
    Exit;
  FText.Append('<div class="wide"><table><tr><th>File</th><th class="num">Number</th><th>Components and lines</th></tr>' + LF);
  var First:= 0;
  while First <= High(pRow.Places) do
  begin
    var Path:= pRow.Places[First].FilePath;
    var Next:= First + 1;
    while (Next <= High(pRow.Places)) and SameText(pRow.Places[Next].FilePath, Path) do
      Inc(Next);
    FText.AppendFormat('<tr><td>%s%s</td><td class="num">%d</td><td class="links">', [HtmlEscape(ShortPath(Path)),
      if FBinary.ContainsKey(AnsiLowerCase(Path)) then ' <span class="tag">binary form, lines of its text</span>' else '', Next - First]);
    for var I:= First to Next - 1 do
      FText.Append(Link(Path, pRow.Places[I].Line, PlaceText(pRow.Places[I]))).Append(' ');
    FText.Append('</td></tr>' + LF);
    First:= Next;
  end;
  FText.Append('</table></div>' + LF);
end;

procedure TComponentPage.AddClass(const pRow: TCensusClass);
begin
  var Library_:= if pRow.Origin.Library_ = '' then NOT_KNOWN else pRow.Origin.Library_;
  FText.AppendFormat('<details data-k="%s"><summary><b>%s</b><span class="n">%s</span><span class="tag%s">%s</span>',
    [HtmlEscape(AnsiLowerCase(pRow.Name + ' ' + pRow.Origin.UnitName + ' ' + Library_)), HtmlEscape(pRow.Name),
    if pRow.Components = 0 then 'on no form' else Format('%d in %s', [pRow.Components, Counted(pRow.Forms, 'form', 'forms')]),
    if pRow.Origin.Library_ = '' then ' warn' else '', HtmlEscape(if pRow.Origin.Library_ = '' then 'library not known' else Library_)]);
  if pRow.Creates > 0 then
    FText.AppendFormat('<span class="tag">created in code: %d</span>', [pRow.Creates]);
  if pRow.Overrides > 0 then
    FText.AppendFormat('<span class="tag">changed in descendant forms: %d</span>', [pRow.Overrides]);
  FText.AppendFormat('</summary>' + LF + '<p class="muted">Unit: %s</p>' + LF, [HtmlEscape(if pRow.Origin.UnitName = '' then NOT_KNOWN else pRow.Origin.UnitName)]);
  AddProps('Property', pRow, False);
  AddProps('Event', pRow, True);
  AddWhere(pRow);
  FText.Append('</details>' + LF);
end;

procedure TComponentPage.AddHeader;
begin
  var Total:= 0;
  for var Row in FData.Classes do
    Inc(Total, Row.Components);
  FText.AppendFormat('<header><div><h1>Components of %s</h1><p class="muted">%s of %s in %s, %d of them binary</p></div>' + LF,
    [HtmlEscape(ExtractFileName(ExcludeTrailingPathDelimiter(FData.Source))), Counted(Total, 'component', 'components'),
    Counted(Length(FData.Classes), 'class', 'classes'), Counted(Length(FData.Forms.Forms), 'form', 'forms'), FData.Forms.BinaryCount]);
  FText.Append('<div id="tools"><div id="tabs" role="group" aria-label="Views">');
  if FData.Target <> '' then
    FText.Append('<button type="button" data-v="fit">Fit</button>');
  FText.Append('<button type="button" data-v="classes">Classes</button><button type="button" data-v="libraries">Libraries</button>' +
    '<button type="button" data-v="units">Units</button><button type="button" data-v="unknown">Not known</button></div>' + LF +
    '<input id="find" type="search" aria-label="Filter by class, unit or library" placeholder="Filter by class, unit or library">' + LF +
    '<label class="muted">Open source in <select id="editor"><option value="ide">RAD Studio</option><option value="vscode">VS Code</option></select></label></div></header>' + LF);
end;

procedure TComponentPage.AddClasses;
begin
  FText.Append('<section id="classes"><h2>Classes</h2><p class="muted">Select a class to see the properties its form files set and the components with their lines. ' +
    'A property counts where a form file or the code sets it, not where it keeps its default.</p>' + LF);
  for var Row in FData.Classes do
    AddClass(Row);
  FText.Append('</section>' + LF);
end;

procedure TComponentPage.AddLibraries;
begin
  FText.Append('<section id="libraries"><h2>Libraries</h2><div class="wide"><table><tr><th>Library</th><th class="num">Classes</th><th class="num">Components</th></tr>' + LF);
  for var Row in Libraries do
    FText.AppendFormat('<tr><td><a class="lib" href="#classes">%s</a></td><td class="num">%d</td><td class="num">%d</td></tr>' + LF, [HtmlEscape(Row.Name), Row.Classes, Row.Components]);
  FText.Append('</table></div></section>' + LF);
end;

procedure TComponentPage.AddFits;
begin
  if FData.Target = '' then
    Exit;
  FText.AppendFormat('<section id="fit"><h2>Can %s take their place?</h2>' + LF, [HtmlEscape(FData.Target)]);
  for var Fit in FData.Fits do
  begin
    FText.AppendFormat('<details open><summary><b>%s</b><span class="n">%s, %d of %d used properties and events do not fit</span></summary>' + LF,
      [HtmlEscape(Fit.ClassName), Counted(Fit.Components, 'component', 'components'), Fit.BreakCount, Length(Fit.Rows)]);
    if Fit.QName = '' then
      FText.Append('<p class="warn">The class is in no index: types and event parameters are not compared.</p>' + LF);
    FText.Append('<div class="wide"><table><tr><th>Property</th><th>Result</th><th class="num">Components</th><th class="num">Places in code</th><th>Types</th><th>Places</th></tr>' + LF);
    for var Row in Fit.Rows do
    begin
      FText.AppendFormat('<tr><td>%s</td><td%s>%s</td><td class="num">%d</td><td class="num">%d</td><td>%s</td><td class="links">', [HtmlEscape(Row.Path),
        if Row.Breaks then ' class="bad"' else '', FIT_STATUS_WORDS[Row.Status], Row.Components, Row.CodePlaces, HtmlEscape(Row.Detail)]);
      if Row.Breaks or FData.AllPlaces then
        for var Place in Row.Places do
          FText.Append(Link(Place.FilePath, Place.Line, (ShortPath(Place.FilePath) + ' ' + Place.Component).TrimRight)).Append(' ');
      FText.Append('</td></tr>' + LF);
    end;
    FText.Append('</table></div></details>' + LF);
  end;
  FText.Append('</section>' + LF);
end;

procedure TComponentPage.AddUnits;
begin
  FText.Append('<section id="units"><h2>Units that give no component and no type</h2>' + LF);
  if Length(FData.Code.Units) = 0 then
    FText.Append('<p class="muted">Not known: this needs the index of the project and is not shown for chosen classes.</p>' + LF)
  else
    FText.Append('<p class="muted">Entries of a uses clause. A unit can be needed all the same: for a routine, a constant, or what it does when the program starts.</p>' + LF);
  for var Row in FData.Code.Units do
  begin
    if Length(Row.Idle) = 0 then
      Continue;
    FText.AppendFormat('<details data-k="%s"><summary><b>%s</b><span class="n">%d of %s</span><span class="tag">%s</span></summary><p class="links">' + LF,
      [HtmlEscape(AnsiLowerCase(Row.UnitName + ' ' + Row.Library_)), HtmlEscape(Row.UnitName), Length(Row.Idle), Counted(Row.Files, 'uses clause', 'uses clauses'),
      HtmlEscape(if Row.Library_ = '' then 'library not known' else Row.Library_)]);
    for var Use in Row.Idle do
      FText.Append(Link(Use.FilePath, Use.Line, ShortPath(Use.FilePath))).Append(' ')
        .Append(if Use.OtherNames = 0 then 'nothing of it found' else Counted(Use.OtherNames, 'other name used', 'other names used')).Append('<br>' + LF);
    FText.Append('</p></details>' + LF);
  end;
  FText.Append('</section>' + LF);
end;

procedure TComponentPage.AddNotKnown;
begin
  FText.Append('<section id="unknown"><h2>What this report does not know</h2><ul>' + LF);
  for var Item in FData.NotKnown do
    FText.Append('<li>').Append(HtmlEscape(Item)).Append('</li>' + LF);
  for var Problem in FData.Forms.Problems do
    FText.Append('<li>Could not be read: ').Append(HtmlEscape(Problem)).Append('</li>' + LF);
  if Length(FData.NotKnown) + Length(FData.Forms.Problems) = 0 then
    FText.Append('<li>Nothing is open.</li>' + LF);
  FText.AppendFormat('</ul><p class="muted">Read: %s and %s of %s.</p></section>' + LF, [Counted(Length(FData.Forms.Forms), 'form', 'forms'),
    Counted(FData.Code.FilesRead, 'code file', 'code files'), HtmlEscape(FData.Source)]);
end;

function TComponentPage.Build: string;
begin
  FText.Append('<!DOCTYPE html>' + LF + '<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">' + LF);
  FText.Append('<meta http-equiv="Content-Security-Policy" content="default-src ''none''; style-src ''unsafe-inline''; script-src ''unsafe-inline''">' + LF);
  FText.Append('<title>').Append(HtmlEscape(ExtractFileName(ExcludeTrailingPathDelimiter(FData.Source)))).Append(' - components</title>' + LF + '<style>' + LF + PAGE_STYLE + LF + '</style>' + LF);
  FText.Append('<script>document.documentElement.className="js"</script></head>' + LF + '<body>' + LF);
  AddHeader;
  FText.Append('<main>' + LF);
  AddFits;
  AddClasses;
  AddLibraries;
  AddUnits;
  AddNotKnown;
  FText.Append('</main>' + LF + '<script>' + LF + PAGE_SCRIPT + LF + '</script>' + LF + '</body></html>' + LF);
  Result:= FText.ToString;
end;

function ComponentReportHtml(const pData: TComponentPageData): string;
begin
  var Page:= TComponentPage.Create(pData);
  try
    Result:= Page.Build;
  finally
    Page.Free;
  end;
end;

end.
