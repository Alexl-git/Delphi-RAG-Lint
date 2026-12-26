unit DRagLint.Report.CodeListsHtml;

{ The page of `code-list --html`: one section per list, a filter over all of them. Pure: lists in, one HTML text out. }

interface

uses
  DRagLint.Report.CodeLists;  // dl:unit DRagLint.Report.CodeLists accepted -- the names of the lists belong to the report

/// <summary>The lists as one HTML document.</summary>
/// <param name="ALists">The lists, in the order to show.</param>
/// <param name="ATitle">What was read, for the head of the page.</param>
/// <param name="ANotes">Plain sentences for the foot of the page.</param>
/// <returns>7-bit text; style and script are inside and nothing is fetched. It follows the light or dark setting of the reader and works
/// without the script (then without the filter).</returns>
/// <remarks>Each place is a draglint:// link whose text is the file name and the line.</remarks>
function CodeListsHtml(const ALists: TArray<TCodeList>; const ATitle: string; const ANotes: TArray<string>): string;

implementation

uses
  System.SysUtils
  , DRagLint.Charts.Text
  , DRagLint.Site.Html
  ;

const
  LF = #10;
  PAGE_STYLE =
    ':root{color-scheme:light dark;--bg:#f4f6f9;--card:#fff;--ink:#1b2430;--muted:#566274;--line:#d5dbe4;--accent:#1d5fc2}' + LF +
    '@media (prefers-color-scheme:dark){:root{--bg:#12161c;--card:#1c232d;--ink:#e5e9ef;--muted:#a0acbb;--line:#364150;--accent:#82b1ff}}' + LF +
    '*{box-sizing:border-box}[hidden]{display:none!important}body{margin:0;background:var(--bg);color:var(--ink);font:14px/1.45 "Segoe UI",system-ui,sans-serif}' + LF +
    'header{position:sticky;top:0;display:flex;flex-wrap:wrap;align-items:center;gap:8px 20px;padding:10px 20px;background:var(--card);border-bottom:1px solid var(--line)}' + LF +
    'h1{font-size:19px;margin:0}main{max-width:1500px;margin:0 auto;padding:14px 20px}.muted{color:var(--muted)}' + LF +
    'a{color:var(--accent);text-decoration:none}a:hover{text-decoration:underline}:focus-visible{outline:2px solid var(--accent);outline-offset:2px}' + LF +
    '#find{display:none;font:inherit;color:inherit;width:300px;padding:6px 10px;border:1px solid var(--line);border-radius:6px;background:var(--bg)}.js #find{display:block}' + LF +
    'details{background:var(--card);border:1px solid var(--line);border-radius:8px;margin:8px 0;padding:0 14px}summary{cursor:pointer;padding:9px 0}summary b{font-size:15px}' + LF +
    '.n{color:var(--muted);margin-left:10px;font-variant-numeric:tabular-nums}.wide{overflow-x:auto;margin:0 0 10px}table{border-collapse:collapse;font-size:13px}' + LF +
    'th{text-align:left;color:var(--muted);font-weight:600}th,td{padding:3px 16px 3px 0;vertical-align:top;border-bottom:1px solid var(--line)}td{overflow-wrap:anywhere}td:first-child{white-space:nowrap}';
  PAGE_SCRIPT =
    '(()=>{const find=document.getElementById("find"),lists=[...document.querySelectorAll("details")];' + LF +
    'find.oninput=()=>{const q=find.value.trim().toLowerCase();lists.forEach(d=>{let n=0;d.querySelectorAll("tr.r").forEach(r=>{const hit=!q||r.textContent.toLowerCase().includes(q);r.hidden=!hit;if(hit)n++;});' +
    'd.querySelector(".n").textContent=n;d.hidden=q!==""&&n===0;});};})();';

procedure AddList(AText: TStringBuilder; const AList: TCodeList; AOpen: Boolean);
begin
  AText.AppendFormat('<details%s><summary><b>%s</b><span class="n">%d</span> <span class="muted">%s</span></summary>' + LF, [if AOpen then ' open' else '',
    CODE_LIST_NAMES[AList.ListKind], Length(AList.Rows), HtmlEscape(CODE_LIST_TITLES[AList.ListKind])]);
  if AList.Rows <> nil then
  begin
    AText.Append('<div class="wide"><table><tr><th>Place</th><th>Name</th><th>Kind</th>');
    for var LColumn: string in AList.Columns do AText.Append('<th>').Append(LColumn.Replace('_', ' ')).Append('</th>');
    AText.Append('</tr>' + LF);
    for var LRow: TCodeListRow in AList.Rows do
    begin
      AText.AppendFormat('<tr class="r"><td><a href="%s">%s:%d</a></td><td>%s</td><td>%s</td>', [RowHref(LRow.Path, LRow.Line),
        HtmlEscape(ExtractFileName(LRow.Path)), LRow.Line, HtmlEscape(LRow.Name), HtmlEscape(LRow.Kind)]);
      for var LValue: string in LRow.Values do AText.Append('<td>').Append(HtmlEscape(LValue)).Append('</td>');
      AText.Append('</tr>' + LF);
    end;
    AText.Append('</table></div>');
  end;
  AText.Append('</details>' + LF);
end;

function CodeListsHtml(const ALists: TArray<TCodeList>; const ATitle: string; const ANotes: TArray<string>): string;
begin
  var LText: TStringBuilder:= TStringBuilder.Create;
  try
    LText.Append('<!DOCTYPE html>' + LF + '<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">' + LF)
      .Append('<meta http-equiv="Content-Security-Policy" content="default-src ''none''; style-src ''unsafe-inline''; script-src ''unsafe-inline''">' + LF)
      .Append('<title>').Append(HtmlEscape(ATitle)).Append(' - code lists</title>' + LF + '<style>' + LF + PAGE_STYLE + LF + '</style>' + LF)
      .Append('<script>document.documentElement.className="js"</script></head>' + LF + '<body>' + LF)
      .Append('<header><h1>Code lists of ').Append(HtmlEscape(ATitle)).Append('</h1><input id="find" type="search" aria-label="Filter all lists" ' +
        'placeholder="Filter by unit, name or value"></header>' + LF + '<main>' + LF);
    for var LList: TCodeList in ALists do AddList(LText, LList, Length(ALists) = 1);
    for var LNote: string in ANotes do LText.Append('<p class="muted">').Append(HtmlEscape(LNote)).Append('</p>' + LF);
    LText.Append('</main>' + LF + '<script>' + LF + PAGE_SCRIPT + LF + '</script>' + LF + '</body></html>' + LF);
    Result:= LText.ToString;
  finally
    LText.Free;
  end;
end;

end.