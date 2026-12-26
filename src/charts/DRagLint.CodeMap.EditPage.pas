unit DRagLint.CodeMap.EditPage;

{ drag-lint 2.9 -- the pages of `codemap edit` and `codemap list --html`. Pure: values in, one text out.

  The script only shows menus and tells the program behind the page what was clicked (`v` is the bridge version of
  DragLint.Plugin.ChartHost). Without such a program, in a browser, the page stays read only and says so. The policy in the head names the
  hash of this script, so nothing that comes with a name or a note can run. }

interface

uses
  DRagLint.CodeMap.Index;

type
  /// <summary>What the page of a map says beside the map.</summary>
  TCodeMapEditState = record
    /// <summary>The map as the command named it; the page sends it back with every click.</summary>
    Map: string;
    /// <summary>True when the working copy differs from the file of the map.</summary>
    Unsaved: Boolean;
    /// <summary>What the last step did, or why it was refused; '' = nothing to say.</summary>
    Said: string;
    /// <summary>True when Said is a refusal.</summary>
    Refused: Boolean;
  end;

  /// <summary>One line of the list of the maps.</summary>
  TCodeMapListItem = record
    /// <summary>The name.</summary>
    Name: string;
    /// <summary>How many nodes it has.</summary>
    Nodes: Integer;
    /// <summary>The note on it.</summary>
    Note: string;
    /// <summary>Why it cannot be read; '' = it can.</summary>
    Problem: string;
  end;

/// <summary>The page of a map with the menus to change it.</summary>
/// <param name="pPicture">The working copy with its links.</param>
/// <param name="pState">What the page says beside it.</param>
/// <returns>The whole document, 7-bit. Unlike CodeMapHtml it holds full paths, for a double click on a node: it is for a window on this machine
/// and not to be passed on.</returns>
function CodeMapEditHtml(const pPicture: TCodeMapPicture; const pState: TCodeMapEditState): string;

/// <summary>The page with the maps of an index: open one, make a new one.</summary>
/// <param name="pItems">The maps.</param>
/// <param name="pFolder">Where they are.</param>
/// <param name="pJson">The answer of `codemap list --json`; it stands in the element `codemap-data`.</param>
/// <returns>The whole document, 7-bit.</returns>
function CodeMapListHtml(const pItems: TArray<TCodeMapListItem>; const pFolder, pJson: string): string;

implementation

uses
  System.Hash,
  System.JSON,
  System.NetEncoding,
  System.SysUtils,
  DRagLint.Core.JsonFile,
  DRagLint.CodeMap.Render;

const
  LF = #10;
  EDIT_CSS = '[hidden]{display:none!important}#bar{display:flex;flex-wrap:wrap;gap:8px;align-items:center;margin:10px 0}#mark{font-weight:600}' + LF +
    'button,input{font:inherit;color:var(--ink);background:var(--panel);border:1px solid var(--line);border-radius:5px;padding:4px 10px}button{cursor:pointer}' + LF +
    'button:hover:enabled,button:focus-visible,input:focus-visible,.node:focus-visible rect{outline:2px solid #2f7ed8;outline-offset:1px}button:disabled{color:var(--muted);cursor:default}' + LF +
    '.live .node{cursor:pointer}.node{outline:none}#menu{position:absolute;z-index:9;display:flex;flex-direction:column;gap:2px;width:290px;padding:8px;background:var(--panel);' +
    'border:1px solid var(--line);border-radius:8px;box-shadow:0 6px 24px #0006}#menu>button{border-color:transparent;text-align:left}#menu b{padding:2px 10px;overflow-wrap:anywhere}' + LF +
    '#menu div{display:flex;gap:4px;padding:2px 0}#menu input{flex:1;min-width:0}#said{min-height:1.5em;margin:6px 0}' + LF;

  { "step" is a word of CODE_MAP_STEPS or "list" }
  EDIT_SCRIPT =
    '(()=>{const host=window.chrome&&window.chrome.webview;if(!host)return;' + LF +
    'const $=i=>document.getElementById(i),s=JSON.parse($("codemap-edit").textContent),menu=$("menu"),said=$("said");let at=null;' + LF +
    '$("readonly").hidden=true;$("bar").hidden=false;document.body.classList.add("live");' + LF +
    'const say=(step,name,text)=>{said.className="muted";said.textContent="Working ...";host.postMessage({v:1,kind:"codemap",map:s.map,step:step,name:name||"",text:text||""});};' + LF +
    'const close=()=>{if(menu)menu.hidden=true;at=null;};' + LF +
    'const show=g=>{const n=s.nodes[+g.dataset.n],r=g.getBoundingClientRect();at=n;$("menuname").textContent=n.name;' + LF +
    'menu.querySelectorAll("[data-kin]").forEach(b=>{b.hidden=!n.kins.includes(b.dataset.step);});$("source").hidden=!n.file;$("ungroup").hidden=!n.group;' + LF +
    '$("group").value=n.group;$("note").value=n.note;menu.hidden=false;' + LF +
    'menu.style.left=Math.max(4,Math.min(r.left+scrollX,scrollX+document.documentElement.clientWidth-menu.offsetWidth-4))+"px";' + LF +
    'menu.style.top=(r.bottom+menu.offsetHeight+4>innerHeight&&r.top>menu.offsetHeight?r.top+scrollY-menu.offsetHeight-4:r.bottom+scrollY+4)+"px";};' + LF +
    'const source=n=>{if(n&&n.file)host.postMessage({v:1,kind:"open",file:n.file,line:n.line});};' + LF +
    'document.querySelectorAll(".node").forEach(g=>{g.setAttribute("tabindex","0");g.setAttribute("role","button");g.addEventListener("click",()=>show(g));' + LF +
    'g.addEventListener("dblclick",()=>{close();source(s.nodes[+g.dataset.n]);});' + LF +
    'g.addEventListener("keydown",e=>{if(e.key==="Enter"||e.key===" "){e.preventDefault();show(g);menu.querySelector("button:not([hidden])").focus();}});});' + LF +
    'document.addEventListener("click",e=>{if(menu&&!menu.contains(e.target)&&!e.target.closest(".node"))close();});' + LF +
    'document.addEventListener("keydown",e=>{if(e.key==="Escape")close();});' + LF +
    'let sure=false;document.querySelectorAll("button[data-step]").forEach(b=>b.addEventListener("click",()=>{const step=b.dataset.step,field=b.dataset.from&&$(b.dataset.from),' + LF +
    'text=field?field.value.trim():"",n=menu&&menu.contains(b)?at:null;if(field&&!text&&step!=="note"){field.focus();return;}' + LF +
    'if(step==="discard"&&!sure){sure=true;b.textContent="Discard them?";return;}close();' + LF +
    'if(step==="open"||step==="new"||step==="add")say(step,b.dataset.name||text);else say(step,n?n.name:"",text);}));' + LF +
    'document.querySelectorAll("input[data-go]").forEach(i=>i.addEventListener("keydown",e=>{if(e.key==="Enter")$(i.dataset.go).click();}));' + LF +
    'if($("source"))$("source").addEventListener("click",()=>{const n=at;close();source(n);});' + LF +
    '})();';
  MENU = '<div id="menu" role="menu" hidden><b id="menuname"></b>' + LF +
    '<button type="button" data-step="callers" data-kin>Show callers</button>' + LF +
    '<button type="button" data-step="callees" data-kin>Show what it calls</button>' + LF +
    '<button type="button" data-step="used-by" data-kin>Show users</button>' + LF +
    '<button type="button" data-step="uses" data-kin>Show what it uses</button>' + LF +
    '<button type="button" data-step="ancestors" data-kin>Show ancestors</button>' + LF +
    '<button type="button" data-step="descendants" data-kin>Show descendants</button>' + LF +
    '<button type="button" data-step="fields" data-kin>Show fields</button>' + LF +
    '<div><input id="group" data-go="setgroup" placeholder="group" aria-label="Group" spellcheck="false"><button type="button" id="setgroup" data-step="group" data-from="group">Put in group</button></div>' + LF +
    '<button type="button" id="ungroup" data-step="ungroup">Take out of its group</button>' + LF +
    '<div><input id="note" data-go="setnote" placeholder="note" aria-label="Note"><button type="button" id="setnote" data-step="note" data-from="note">Set note</button></div>' + LF +
    '<button type="button" id="source">Open the declaration</button>' + LF +
    '<button type="button" data-step="remove">Remove from the map</button></div>' + LF;
  READ_ONLY = '<p class="muted" id="readonly">This page is read only here: a browser cannot change a map. Open the map in the DL Console (Charts, "Project: Maps") ' +
    'or in RAD Studio (drag-lint &gt; Reports &gt; Maps of the project).</p>' + LF;

{ The script may run because its hash is in the policy. }
function Policy: string;
begin
  Result:= CODE_MAP_POLICY + '; script-src ''sha256-' + TNetEncoding.Base64.EncodeBytesToString(THashSHA2.GetHashBytes(EDIT_SCRIPT)) + '''';
end;

function ScriptElement: string;
begin
  Result:= '<script>' + EDIT_SCRIPT + '</script>' + LF;
end;

function SaidLine(const pText: string; pRefused: Boolean): string;
begin
  Result:= Format('<p id="said" role="status" class="%s">%s</p>' + LF, [if pRefused then 'bad' else 'muted', Escaped(pText)]);
end;

function KinsOf(const pSpot: TCodeMapSpot): TJSONArray;
begin
  Result:= TJSONArray.Create;
  if pSpot.State <> cmsOk then Exit;
  for var Kin: TCodeMapKin:= Low(TCodeMapKin) to High(TCodeMapKin) do
    if KinFits(pSpot.Target.Kind, Kin) then Result.Add(CODE_MAP_KINS[Kin]);
end;

function EditJson(const pPicture: TCodeMapPicture; const pState: TCodeMapEditState): string;
begin
  var Root: TJSONObject:= TJSONObject.Create;
  try
    Root.AddPair('schema', 'codemap-edit/1').AddPair('map', pState.Map).AddPair('unsaved', TJSONBool.Create(pState.Unsaved))
      .AddPair('refused', TJSONBool.Create(pState.Refused));
    var Nodes: TJSONArray:= TJSONArray.Create;
    Root.AddPair('nodes', Nodes);
    for var Spot: TCodeMapSpot in pPicture.Spots do
      Nodes.AddElement(TJSONObject.Create.AddPair('name', Spot.Node.Name).AddPair('file', Spot.Target.FullPath).AddPair('line', TJSONNumber.Create(Spot.Target.Line))
        .AddPair('group', Spot.Node.Group).AddPair('note', Spot.Node.Note).AddPair('kins', KinsOf(Spot)));
    Result:= AsciiJson(JsonDocText(Root));
  finally
    Root.Free;
  end;
end;

function CodeMapEditHtml(const pPicture: TCodeMapPicture; const pState: TCodeMapEditState): string;
begin
  var Parts: TCodeMapPageParts:= Default(TCodeMapPageParts);
  Parts.Policy:= Policy;
  Parts.Style:= EDIT_CSS;
  Parts.Top:= READ_ONLY + '<div id="bar" hidden><span id="mark"' + (if pState.Unsaved then '>unsaved changes' else ' class="muted">saved') + '</span>' + LF +
    '<button type="button" id="save" data-step="save"' + (if pState.Unsaved then '' else ' disabled') + '>Save</button>' + LF +
    (if pState.Unsaved then '<button type="button" id="discard" data-step="discard">Discard changes</button>' + LF else '') +
    '<input id="newname" data-go="saveas" placeholder="new name" aria-label="New name"><button type="button" id="saveas" data-step="save-as" data-from="newname">Save as</button>' + LF +
    '<input id="addname" data-go="add" size="34" placeholder="Unit.Class.Method" aria-label="Qualified name" spellcheck="false">' +
    '<button type="button" id="add" data-step="add" data-from="addname">Add to the map</button>' + LF +
    '<button type="button" id="maps" data-step="list">All maps</button></div>' + LF + SaidLine(pState.Said, pState.Refused);
  Parts.Bottom:= MENU + JsonElement('codemap-edit', EditJson(pPicture, pState)) + ScriptElement;
  Result:= CodeMapPage(pPicture, Parts);
end;

function CodeMapListHtml(const pItems: TArray<TCodeMapListItem>; const pFolder, pJson: string): string;
begin
  var Text: TStringBuilder:= TStringBuilder.Create;
  try
    Text.Append('<!DOCTYPE html>' + LF + '<html lang="en"><head><meta charset="utf-8"><meta name="color-scheme" content="light dark">' + LF);
    Text.Append('<meta http-equiv="Content-Security-Policy" content="').Append(Policy).Append('">' + LF + '<title>Maps</title>' + LF + '<style>' + LF)
      .Append(CODE_MAP_CSS).Append(EDIT_CSS).Append('.live td>span,body:not(.live) .open{display:none}</style></head><body>' + LF + '<h1>Maps of the project</h1>' + LF)
      .Append(READ_ONLY);
    Text.Append('<div id="bar" hidden><input id="newmap" data-go="make" placeholder="name of the new map" aria-label="Name of the new map">' +
      '<button type="button" id="make" data-step="new" data-from="newmap">New map</button></div>' + LF).Append(SaidLine('', False));
    Text.Append('<table><tr><th>Map</th><th>Nodes</th><th>Note</th></tr>' + LF);
    for var Item: TCodeMapListItem in pItems do
      if Item.Problem <> '' then
        Text.AppendFormat('<tr><td>%s</td><td></td><td class="bad">%s</td></tr>' + LF, [Escaped(Item.Name), Escaped(Item.Problem)])
      else
        { the plain name is for a browser, the button for a window of drag-lint }
        Text.AppendFormat('<tr><td><span>%s</span><button type="button" class="open" data-step="open" data-name="%s">%s</button></td><td>%d</td><td>%s</td></tr>' + LF,
          [Escaped(Item.Name), Escaped(Item.Name), Escaped(Item.Name), Item.Nodes, Escaped(Item.Note)]);
    Text.Append('</table>' + LF).AppendFormat('<p class="muted">%d maps in %s</p>' + LF, [Length(pItems), Escaped(pFolder)]);
    Text.Append(JsonElement('codemap-data', pJson)).Append(JsonElement('codemap-edit', '{"schema": "codemap-edit/1", "map": "", "nodes": []}')).Append(ScriptElement)
      .Append('</body></html>' + LF);
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

end.
