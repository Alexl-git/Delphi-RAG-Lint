unit DRagLint.Explorer.Script;

{ drag-lint 2.0 -- Project Explorer: the script of the page, as text.

  The address after '#' is the whole state: '#' the first map, #map=, #area=, #unit= with an optional &class=, #tour=. The
  function route reads it and fills the page, so Back, bookmarks and the links of the tour need nothing of their own. }

interface

/// <summary>The script that makes the page clickable.</summary>
/// <returns>7-bit JavaScript without a script element around it and without '&lt;/script'.</returns>
/// <remarks>It reads the JSON of the element with id 'explorer-data' (DRagLint.Explorer.Html.ExplorerJson), fetches nothing and writes
/// every text with textContent. It needs the element ids that DRagLint.Explorer.Page writes.</remarks>
function ExplorerScript: string;

implementation

const
  LF = #10;
  PAGE_SCRIPT =
    '"use strict";' + LF +
    '(function(){' + LF +
    'const $=id=>document.getElementById(id);' + LF +
    'const M=JSON.parse($("explorer-data").textContent),U=M.units,A=M.areas,MAPS=M.maps;' + LF +
    'const panel=$("panel"),guide=Array.from(panel.childNodes),view=$("view"),crumbs=$("crumbs"),tour=$("tour"),editor=$("editor");' + LF +
    'const search=$("search"),hits=$("hits"),stage=$("stage");' + LF +
    'const svgs=Array.from(document.querySelectorAll(".map")),steps=tour?Array.from(tour.querySelectorAll(".step")):[];' + LF +
    'const SIDE=30,LINES=100,LISTED=100;' + LF +
    '' + LF +
    '/* ---- small tools ---- */' + LF +
    'function el(tag,cls,text){const e=document.createElement(tag);if(cls)e.className=cls;if(text!==undefined)e.textContent=text;return e;}' + LF +
    'function put(parent,...kids){kids.forEach(k=>{if(k!==null&&k!==undefined)parent.append(k);});return parent;}' + LF +
    '/* a long name may break after a dot, a slash or an underscore */' + LF +
    'function link(text,href,cls){const a=el("a",cls||"name");text.split(/(?<=[.\/_])/).forEach((p,i)=>{if(i)a.append(document.createElement("wbr"));a.append(p);});a.href=href;return a;}' + LF +
    'function button(text,cls,run){const b=el("button",cls,text);b.type="button";b.onclick=run;return b;}' + LF +
    'function num(n,one,many){return n+" "+(n===1?one:many||one+"s");}' + LF +
    '/* an area name can say little: its folder is the tip */' + LF +
    'function areaLink(a){const l=link(A[a].name,areaRef(a));if(A[a].folder!==".")l.title="Folder "+A[a].folder;return l;}' + LF +
    'const enc=s=>encodeURIComponent(s).replace(/%2F/g,"/");' + LF +
    'const unitRef=u=>"#unit="+enc(U[u].id),areaRef=a=>"#area="+enc(A[a].id),mapRef=m=>m?"#"+svgs[m].id:"#";' + LF +
    'const classRef=(u,c)=>unitRef(u)+"&class="+enc(c.name);' + LF +
    'function origin(x){return x.summaryFrom==="class"?" (from class "+x.summarySource+")":x.summaryFrom==="header"?" (header comment)":"";}' + LF +
    'function summary(x,tag){if(!x.summary)return null;const p=el(tag||"p","name",x.summary);if(origin(x))put(p,el("span","muted",origin(x)));return p;}' + LF +
    '/* a list that shows the first rows and a button for the rest */' + LF +
    'function list(items,row,limit,cls){' + LF +
    '  const ul=el("ul",cls||"rows");items.slice(0,limit).forEach(i=>ul.append(row(i)));' + LF +
    '  if(items.length<=limit)return ul;' + LF +
    '  const box=el("div");const more=button("Show all "+items.length,"link",()=>{items.slice(limit).forEach(i=>ul.append(row(i)));more.remove();});' + LF +
    '  return put(box,ul,more);' + LF +
    '}' + LF +
    '' + LF +
    '/* ---- source links: the page names the editors, this fills in file and line ---- */' + LF +
    'function place(a){' + LF +
    '  const u=U[+a.dataset.u],t=editor.value;' + LF +
    '  const file=t.startsWith("vscode")?encodeURI(u.path.replace(/\\/g,"/")).replace(/#/g,"%23").replace(/\?/g,"%3F"):encodeURIComponent(u.path);' + LF +
    '  a.href=t.replace("{file}",()=>file).replace("{line}",a.dataset.n);' + LF +
    '}' + LF +
    'function source(u,line,text,cls){' + LF +
    '  if(!editor||!U[u].path)return null;' + LF +
    '  const a=el("a",(cls||"")+" src",text);a.dataset.u=u;a.dataset.n=line;a.title=U[u].id+", line "+line;place(a);return a;' + LF +
    '}' + LF +
    'if(editor){' + LF +
    '  try{const kept=localStorage.getItem("drag-lint-editor");Array.from(editor.options).forEach(o=>{if(o.text===kept)o.selected=true;});}catch(e){}' + LF +
    '  editor.onchange=()=>{document.querySelectorAll("a.src").forEach(place);try{localStorage.setItem("drag-lint-editor",editor.selectedOptions[0].text);}catch(e){}};' + LF +
    '}' + LF +
    '' + LF +
    '/* ---- links between units and areas ---- */' + LF +
    'const uses=U.map(()=>[]),users=U.map(()=>[]),areaUses=A.map(()=>new Map()),areaUsers=A.map(()=>new Map());' + LF +
    'M.links.forEach(l=>{' + LF +
    '  uses[l.from].push(l);users[l.to].push(l);' + LF +
    '  const a=U[l.from].area,b=U[l.to].area;if(a===b||!l.uses)return;' + LF +
    '  areaUses[a].set(b,(areaUses[a].get(b)||0)+l.uses);areaUsers[b].set(a,(areaUsers[b].get(a)||0)+l.uses);' + LF +
    '});' + LF +
    'const unitOf=new Map(U.map((u,i)=>[u.id,i])),areaOf=new Map(A.map((a,i)=>[a.id,i]));' + LF +
    'const homeMap=A.map(()=>0),homeBox=A.map(()=>-1),upMap=MAPS.map(()=>0),upBox=MAPS.map(()=>-1);' + LF +
    'MAPS.forEach((m,k)=>m.boxes.forEach((b,i)=>{' + LF +
    '  if(b.opensMap>=0){upMap[b.opensMap]=k;upBox[b.opensMap]=i;}else b.areas.forEach(a=>{homeMap[a]=k;homeBox[a]=i;});' + LF +
    '}));' + LF +
    '' + LF +
    '/* ---- state ---- */' + LF +
    'let now={kind:"",at:0},lastStep=0,picked=null,first=true,wanted=null;' + LF +
    '' + LF +
    'function setPanel(nodes){panel.hidden=false;panel.replaceChildren(...nodes.filter(n=>n));panel.scrollTop=0;}' + LF +
    'function showGuide(){panel.hidden=false;panel.replaceChildren(...guide);}' + LF +
    'function title(text,kind){const h=el("h2","",text);return put(el("div"),h,el("p","muted",kind));}' + LF +
    'function sumOf(list,f){return list.reduce((n,x)=>n+f(x),0);}' + LF +
    'function charts(target,rows){' + LF +
    '  if(!/^[A-Za-z0-9_.]+$/.test(target)||!/^[A-Za-z0-9_. ()-]+$/.test(M.project))return null;' + LF +
    '  const d=el("details"),s=el("summary","","Draw a chart");' + LF +
    '  put(d,s,el("p","muted","Run one of these in the folder of the index:"));' + LF +
    '  rows.forEach(r=>{' + LF +
    '    const c=el("code");["drag-lint","ask",r[0],"--target",target,"--db",''"''+M.project+''.sqlite"'',"--open"].forEach((w,i)=>put(c,i?" ":"",el("span","",w)));' + LF +
    '    const b=button("Copy","link",()=>{' + LF +
    '      const done=()=>{b.textContent="Copied";},mark=()=>{getSelection().selectAllChildren(c);b.textContent="Selected";};' + LF +
    '      if(navigator.clipboard)navigator.clipboard.writeText(c.textContent).then(done,mark);else mark();' + LF +
    '    });' + LF +
    '    b.setAttribute("aria-label","Copy the command: "+r[1]);' + LF +
    '    put(d,put(el("div"),el("span","",r[1]+" "),b),c);' + LF +
    '  });' + LF +
    '  return d;' + LF +
    '}' + LF +
    '' + LF +
    '/* ---- the map ---- */' + LF +
    'function svgOf(){return svgs[now.at];}' + LF +
    'function light(svg,test,boxes){' + LF +
    '  svg.classList.toggle("focus",!!test);' + LF +
    '  svg.querySelectorAll(".e").forEach(g=>{' + LF +
    '    const k=test?test(+g.dataset.f,+g.dataset.t,+g.dataset.e):"";' + LF +
    '    ["out","in","one"].forEach(c=>g.classList.toggle(c,c===k));' + LF +
    '  });' + LF +
    '  svg.querySelectorAll(".box").forEach(b=>{' + LF +
    '    const i=+b.dataset.b;b.classList.toggle("sel",!!test&&boxes.sel===i);b.classList.toggle("near",!!test&&boxes.near.has(i));' + LF +
    '  });' + LF +
    '}' + LF +
    'function around(b){return (f,t)=>f===b?"out":t===b?"in":"";}' + LF +
    'function nearOf(m,b){const s=new Set();m.arrows.forEach(x=>{if(x.from===b)s.add(x.to);if(x.to===b)s.add(x.from);});return s;}' + LF +
    'function paint(){' + LF +
    '  const svg=svgOf(),m=MAPS[now.at];' + LF +
    '  if(!picked)light(svg,null);' + LF +
    '  else if(picked.box!==undefined)light(svg,around(picked.box),{sel:picked.box,near:nearOf(m,picked.box)});' + LF +
    '  else{const x=m.arrows[picked.arrow];light(svg,(f,t,e)=>e===picked.arrow?"one":"",{sel:-1,near:new Set([x.from,x.to])});}' + LF +
    '}' + LF +
    'function unpick(){picked=null;paint();showGuide();}' + LF +
    'function openBox(b){const x=MAPS[now.at].boxes[b];if(x.area>=0)location.hash=areaRef(x.area);else if(x.opensMap>=0)location.hash=mapRef(x.opensMap);else pickBox(b);}' + LF +
    'function unitRow(u){return put(el("li"),el("span","n",num(U[u].users,"user")),link(U[u].name,unitRef(u)));}' + LF +
    'function areaRow(a){return put(el("li"),el("span","n",num(A[a].units.length,"unit")),areaLink(a));}' + LF +
    'function arrowList(head,cls,m,rows,other){' + LF +
    '  if(!rows.length)return null;' + LF +
    '  rows.sort((a,b)=>m.arrows[b].uses-m.arrows[a].uses||a-b);' + LF +
    '  return put(el("div"),el("h3",cls,head),list(rows,i=>{' + LF +
    '    const x=m.arrows[i],li=el("li");put(li,el("span","n",x.uses),button(m.boxes[other(x)].name,"link",()=>pickArrow(i)));' + LF +
    '    if(x.kind==="back")put(li,el("span","weak","back arrow"));return li;' + LF +
    '  },SIDE));' + LF +
    '}' + LF +
    'function pickBox(b){' + LF +
    '  const m=MAPS[now.at],x=m.boxes[b],units=sumOf(x.areas,a=>A[a].units.length);picked={box:b};paint();' + LF +
    '  svgOf().querySelector(".box.sel").scrollIntoView({block:"nearest",inline:"nearest"});' + LF +
    '  const out=[],inn=[];m.arrows.forEach((a,i)=>{if(a.from===b)out.push(i);if(a.to===b)inn.push(i);});' + LF +
    '  const one=x.area>=0,nodes=[title(x.name,(one?"Area, ":x.opensMap>=0?"Folder, "+num(x.areas.length,"area")+", ":num(x.areas.length,"area")+", ")+num(units,"unit"))];' + LF +
    '  if(one&&A[x.area].folder!==".")nodes.push(el("p","name","Folder "+A[x.area].folder));' + LF +
    '  if(one||x.opensMap>=0)nodes.push(put(el("div","act"),button(one?"Open this area":"Open this folder","btn main",()=>openBox(b))));' + LF +
    '  if(one){' + LF +
    '    nodes.push(el("h3","","Most used units"),list(A[x.area].units.slice(0,5),unitRow,5));' + LF +
    '  }else nodes.push(el("h3","","Areas"),list(x.areas.slice().sort((p,q)=>A[q].units.length-A[p].units.length||p-q),areaRow,x.opensMap>=0?8:SIDE));' + LF +
    '  nodes.push(arrowList("Uses","uses",m,out,a=>a.to),arrowList("Used by","users",m,inn,a=>a.from));' + LF +
    '  if(one)nodes.push(el("h3","","Why is this an area?"),el("p","name",A[x.area].rule));' + LF +
    '  setPanel(nodes);' + LF +
    '}' + LF +
    'const KIND={forward:"A normal arrow: the larger direction of the two, or the only one.",' + LF +
    '  back:"A back arrow: the other direction is larger. It shows that the two need each other; it is a measurement, not an error.",' + LF +
    '  tangle:"Part of a circle: the arrows lead back to where they start. All its boxes are in one layer."};' + LF +
    'function pickArrow(i){' + LF +
    '  const m=MAPS[now.at],x=m.arrows[i],from=new Set(m.boxes[x.from].areas),to=new Set(m.boxes[x.to].areas);picked={arrow:i};paint();' + LF +
    '  const lines=M.links.filter(l=>l.uses&&from.has(U[l.from].area)&&to.has(U[l.to].area));' + LF +
    '  const ul=el("ul","rows");' + LF +
    '  lines.slice(0,LINES).forEach(l=>{' + LF +
    '    const li=put(el("li"),source(l.from,l.line,"line "+l.line,"n"),link(U[l.from].name,unitRef(l.from)),el("span","muted"," uses "),link(U[l.to].name,unitRef(l.to)));' + LF +
    '    ul.append(li);' + LF +
    '  });' + LF +
    '  setPanel([title(m.boxes[x.from].name+" uses "+m.boxes[x.to].name,num(x.uses,"uses entry","uses entries")),el("p","",KIND[x.kind]),' + LF +
    '    put(el("div","act"),button(m.boxes[x.from].name,"btn",()=>pickBox(x.from)),button(m.boxes[x.to].name,"btn",()=>pickBox(x.to))),' + LF +
    '    el("h3","","Units behind this arrow"),ul,lines.length>LINES?el("p","muted",(lines.length-LINES)+" more"):null]);' + LF +
    '}' + LF +
    'svgs.forEach(svg=>{' + LF +
    '  const at=t=>t.closest(".box,.e");' + LF +
    '  svg.addEventListener("click",v=>{' + LF +
    '    const g=at(v.target);if(v.ctrlKey||v.shiftKey||v.metaKey)return;v.preventDefault();' + LF +
    '    if(!g)unpick();else if(g.dataset.b===undefined)pickArrow(+g.dataset.e);' + LF +
    '    else if(v.detail===0&&picked&&picked.box===+g.dataset.b)openBox(+g.dataset.b);' + LF +
    '    else pickBox(+g.dataset.b);' + LF +
    '  });' + LF +
    '  svg.addEventListener("dblclick",v=>{const g=at(v.target);if(g&&g.dataset.b!==undefined)openBox(+g.dataset.b);});' + LF +
    '  svg.addEventListener("mouseover",v=>{const g=at(v.target);if(picked||!g||g.dataset.b===undefined)return;const b=+g.dataset.b;light(svg,around(b),{sel:b,near:nearOf(MAPS[now.at],b)});});' + LF +
    '  svg.addEventListener("mouseout",v=>{if(!picked&&at(v.target))light(svg,null);});' + LF +
    '  svg.addEventListener("keydown",v=>{' + LF +
    '    const dir={ArrowLeft:[-1,0],ArrowRight:[1,0],ArrowUp:[0,-1],ArrowDown:[0,1]}[v.key],g=at(v.target);' + LF +
    '    if(!dir||!g||v.altKey||v.ctrlKey||v.metaKey)return;v.preventDefault();' + LF +
    '    const c=r=>[r.left+r.width/2,r.top+r.height/2],s=c(g.getBoundingClientRect());let best=null,least=Infinity;' + LF +
    '    svg.querySelectorAll(".box").forEach(b=>{' + LF +
    '      const p=c(b.getBoundingClientRect()),dx=p[0]-s[0],dy=p[1]-s[1],along=dx*dir[0]+dy*dir[1],off=Math.abs(dx*dir[1])+Math.abs(dy*dir[0]);' + LF +
    '      if(along<4||(dir[0]&&off>4))return;const d=along*3+off;if(d<least){least=d;best=b;}' + LF +
    '    });' + LF +
    '    if(best)best.focus();' + LF +
    '  });' + LF +
    '});' + LF +
    'const every=$("every");if(every)every.onchange=()=>svgs.forEach(s=>s.classList.toggle("all",every.checked));' + LF +
    '$("zoom").onclick=()=>{' + LF +
    '  const big=$("map").classList.toggle("big");svgs.forEach(s=>s.classList.toggle("big",big));' + LF +
    '  $("zoom").textContent=big?"Whole map":"Larger map";$("zoom").setAttribute("aria-pressed",big);' + LF +
    '  if(picked&&picked.box!==undefined)pickBox(picked.box);' + LF +
    '};' + LF +
    'function showMap(k){' + LF +
    '  $("map").hidden=false;svgs.forEach((s,i)=>s.classList.toggle("on",i===k));' + LF +
    '  if(every)$("quiet").hidden=every.parentNode.hidden=!svgs[k].querySelector(".e:not(.rest)");' + LF +
    '  if(wanted!==null&&MAPS[k].boxes[wanted])pickBox(wanted);else unpick();' + LF +
    '  wanted=null;' + LF +
    '}' + LF +
    '' + LF +
    '/* ---- one area, one unit ---- */' + LF +
    'function column(head,body,cls,note){const c=el("section","col "+(cls||""));if(head)c.append(put(el("h3","",head),note?el("small","",note):null));return put(c,body);}' + LF +
    'function areaSide(head,map,none){' + LF +
    '  const rows=Array.from(map).sort((a,b)=>b[1]-a[1]||a[0]-b[0]);' + LF +
    '  return column(head+(rows.length?" "+num(rows.length,"area"):""),rows.length?list(rows,r=>put(el("li"),el("span","n",r[1]),areaLink(r[0])),SIDE):el("p","muted",none),"",rows.length?"with the number of uses entries":"");' + LF +
    '}' + LF +
    'function showArea(a){' + LF +
    '  const x=A[a],classes=sumOf(x.units,u=>U[u].classes.length),mid=column("",null,"mid");' + LF +
    '  put(mid,el("h2","",x.name),el("p","muted",num(x.units.length,"unit")+", most used first"),list(x.units,u=>{' + LF +
    '    const li=unitRow(u);if(U[u].summary)li.append(summary(U[u],"small"));return li;' + LF +
    '  },LISTED));' + LF +
    '  view.replaceChildren(put(el("div","cols"),areaSide("Used by",areaUsers[a],"No other area uses it."),mid,areaSide("Uses",areaUses[a],"It uses no other area.")));' + LF +
    '  setPanel([title(x.name,"Area, "+num(x.units.length,"unit")+", "+num(classes,"class","classes")),' + LF +
    '    put(el("div","act"),link("Show on the map",mapRef(homeMap[a]),"btn")),' + LF +
    '    el("h3","","Folder"),el("p","name",x.folder==="."?"The top folder":x.folder),' + LF +
    '    el("h3","","Why is this an area?"),el("p","name",x.rule)]);' + LF +
    '  panel.querySelector(".act a").onclick=()=>{wanted=homeBox[a];};' + LF +
    '}' + LF +
    'function unitSide(head,links,end,none){' + LF +
    '  const rows=links.slice().sort((p,q)=>q.calls-p.calls||q.uses-p.uses||end(p)-end(q)),named=sumOf(rows,l=>l.uses?1:0),more=rows.length-named;' + LF +
    '  return column(head+(rows.length?" "+num(named,"unit"):""),rows.length?list(rows,l=>{' + LF +
    '    const u=end(l),li=el("li");if(l.calls)li.append(el("span","n",num(l.calls,"call")));' + LF +
    '    return put(li,link(U[u].name,unitRef(u)),el("small","",A[U[u].area].name+(l.uses?"":", calls only")));' + LF +
    '  },SIDE):el("p","muted",none),"",more?"and "+more+" more by calls only":"");' + LF +
    '}' + LF +
    'function classRow(u,c,on){' + LF +
    '  const li=el("li",on?"on":"");put(li,el("span","n",num(c.members,"member")),link(c.name,classRef(u,c)));' + LF +
    '  if(c.kind!=="class")li.append(el("span","tag",c.kind));' + LF +
    '  return put(li,summary(c,"small"));' + LF +
    '}' + LF +
    'function showUnit(u,name){' + LF +
    '  const x=U[u],mid=column("",null,"mid"),cls=x.classes.find(c=>c.name===name);' + LF +
    '  put(mid,el("h2","",x.name),summary(x),el("h3","",x.classes.length?"Classes and interfaces ("+x.classes.length+")":"No classes or interfaces"));' + LF +
    '  if(x.classes.length)mid.append(list(x.classes,c=>classRow(u,c,c===cls),cls?x.classes.length:SIDE));' + LF +
    '  view.replaceChildren(put(el("div","cols"),unitSide("Used by",users[u],l=>l.from,"No unit of this project uses it."),mid,unitSide("Uses",uses[u],l=>l.to,"It uses no other unit of this project.")));' + LF +
    '  const where=put(el("p"),areaLink(x.area));' + LF +
    '  if(cls)setPanel([title(cls.name,(cls.kind==="interface"?"Interface":"Class")+", "+num(cls.members,"member")),summary(cls)||el("p","muted","No DocInsight summary in the source."),' + LF +
    '    put(el("div","act"),source(u,cls.line,"Open the source","btn main")),el("h3","","Unit"),put(el("p"),link(x.name,unitRef(u))),el("p","muted name",x.id+", line "+cls.line),el("h3","","Charts"),' + LF +
    '    charts(x.name+"."+cls.name,[["class-surface","What it offers"],["hierarchy","Ancestors and descendants"],["class-diagram","Class diagram"]])||el("p","muted","None for this name.")]);' + LF +
    '  else setPanel([title(x.name,"Unit, used by "+x.users+", uses "+sumOf(uses[u],l=>l.uses?1:0)),summary(x)||el("p","muted","No summary in the source."),' + LF +
    '    put(el("div","act"),source(u,x.line,"Open the source","btn main")),el("h3","","Area"),where,el("h3","","File"),el("p","name",x.id),el("h3","","Charts"),' + LF +
    '    charts(x.name,[["deps","Dependencies of this unit"]])||el("p","muted","None for this name.")]);' + LF +
    '  const on=mid.querySelector("li.on");if(on&&!first)on.scrollIntoView({block:"nearest",inline:"nearest"});' + LF +
    '}' + LF +
    '' + LF +
    '/* ---- tour ---- */' + LF +
    'function showTour(n){' + LF +
    '  lastStep=n;panel.hidden=true;tour.classList.add("on");' + LF +
    '  steps.forEach((s,i)=>s.classList.toggle("on",i===n-1));' + LF +
    '  $("steps").querySelectorAll("a").forEach((a,i)=>{a.classList.toggle("on",i===n-1);if(i===n-1)a.setAttribute("aria-current","step");else a.removeAttribute("aria-current");});' + LF +
    '  $("count").textContent="Step "+n+" of "+steps.length;' + LF +
    '  [["prev",n-1],["next",n+1]].forEach(p=>{const a=$(p[0]),ok=p[1]>=1&&p[1]<=steps.length;if(ok){a.href="#tour="+p[1];a.removeAttribute("aria-disabled");}else{a.removeAttribute("href");a.setAttribute("aria-disabled","true");}});' + LF +
    '}' + LF +
    'steps.forEach((s,i)=>$("steps").append(link((i+1)+". "+s.querySelector("h2").textContent,"#tour="+(i+1))));' + LF +
    '' + LF +
    '/* ---- address, way back ---- */' + LF +
    'function trail(parts){' + LF +
    '  const way=[];parts.forEach((p,i)=>{if(i)way.push(el("i","","/"));way.push(p[1]!==null?link(p[0],p[1]):el("b","",p[0]));});' + LF +
    '  if(lastStep&&now.kind!=="tour")way.push(link("Back to tour step "+lastStep,"#tour="+lastStep,"back"));' + LF +
    '  crumbs.replaceChildren(...way);' + LF +
    '}' + LF +
    'function mapTrail(k){const t=[];for(let m=k;m>0;m=upMap[m])t.unshift([MAPS[upMap[m]].boxes[upBox[m]].name,mapRef(m)]);t.unshift([M.project,"#"]);return t;}' + LF +
    'function read(){' + LF +
    '  const p={};location.hash.slice(1).split("&").forEach(x=>{const i=x.indexOf("=");if(i>0)try{p[x.slice(0,i)]=decodeURIComponent(x.slice(i+1));}catch(e){}});' + LF +
    '  if(p.unit!==undefined&&unitOf.has(p.unit)){const at=unitOf.get(p.unit);return{kind:"unit",at,cls:U[at].classes.some(c=>c.name===p.class)?p.class:undefined};}' + LF +
    '  if(p.area!==undefined&&areaOf.has(p.area))return{kind:"area",at:areaOf.get(p.area)};' + LF +
    '  if(p.tour!==undefined&&steps.length)return{kind:"tour",at:Math.min(steps.length,Math.max(1,parseInt(p.tour,10)||1))};' + LF +
    '  const k=svgs.findIndex(s=>"#"+s.id===location.hash);return{kind:"map",at:Math.max(0,k)};' + LF +
    '}' + LF +
    'function route(){' + LF +
    '  now=read();picked=null;closeHits();' + LF +
    '  const t=now.kind;$("map").hidden=t!=="map";view.hidden=t!=="area"&&t!=="unit";if(tour&&t!=="tour")tour.classList.remove("on");' + LF +
    '  let way;' + LF +
    '  if(t==="unit"){const x=U[now.at];showUnit(now.at,now.cls);way=mapTrail(homeMap[x.area]).concat([[A[x.area].name,areaRef(x.area)],[x.name,now.cls?unitRef(now.at):null]]);if(now.cls)way.push([now.cls,null]);}' + LF +
    '  else if(t==="area"){showArea(now.at);way=mapTrail(homeMap[now.at]).concat([[A[now.at].name,null]]);}' + LF +
    '  else if(t==="tour"){showTour(now.at);way=[[M.project,"#"],["Tour",null]];}' + LF +
    '  else{showMap(now.at);way=mapTrail(now.at);way[way.length-1][1]=null;}' + LF +
    '  trail(way);' + LF +
    '  $("tab-map").classList.toggle("on",t!=="tour");if($("tab-tour")){$("tab-tour").classList.toggle("on",t==="tour");$("tab-tour").href="#tour="+(lastStep||1);}' + LF +
    '  document.title=(t==="map"&&!now.at?"":way[way.length-1][0]+" - ")+M.project+" - Project Explorer";' + LF +
    '  if(!first){stage.scrollTop=0;if(t!=="map"){const h=(t==="tour"?steps[now.at-1]:view).querySelector("h2");if(h){h.tabIndex=-1;h.focus({preventScroll:true});}}}' + LF +
    '  first=false;' + LF +
    '}' + LF +
    'function up(){' + LF +
    '  if(now.kind==="unit")location.hash=now.cls?unitRef(now.at):areaRef(U[now.at].area);' + LF +
    '  else if(now.kind==="area"){wanted=homeBox[now.at];location.hash=mapRef(homeMap[now.at]);}' + LF +
    '  else if(now.kind==="tour")location.hash="#";' + LF +
    '  else if(picked)unpick();' + LF +
    '  else if(now.at){wanted=upBox[now.at];location.hash=mapRef(upMap[now.at]);}' + LF +
    '}' + LF +
    '' + LF +
    '/* ---- search ---- */' + LF +
    'const names=[];' + LF +
    'A.forEach((a,i)=>names.push({name:a.name,kind:"area",rank:a.units.length,href:areaRef(i),more:num(a.units.length,"unit")}));' + LF +
    'U.forEach((u,i)=>{' + LF +
    '  names.push({name:u.name,kind:"unit",rank:u.users,href:unitRef(i),more:A[u.area].name});' + LF +
    '  u.classes.forEach(c=>names.push({name:c.name,kind:c.kind,rank:c.members,href:classRef(i,c),more:u.name}));' + LF +
    '});' + LF +
    'names.forEach(n=>{n.low=n.name.toLowerCase();});' + LF +
    'let found=[],at=-1;' + LF +
    'function score(low,q){if(low===q)return 0;if(low.startsWith(q))return 1;if(low.includes("."+q)||/^[ti]/.test(low)&&low.startsWith(q,1))return 2;return low.includes(q)?3:9;}' + LF +
    'function closeHits(){hits.hidden=true;search.setAttribute("aria-expanded","false");search.removeAttribute("aria-activedescendant");at=-1;}' + LF +
    'function mark(i){' + LF +
    '  const rows=hits.querySelectorAll("[role=option]");if(!rows.length)return;' + LF +
    '  at=(i+rows.length)%rows.length;rows.forEach((r,k)=>{r.classList.toggle("on",k===at);r.setAttribute("aria-selected",k===at);});' + LF +
    '  rows[at].scrollIntoView({block:"nearest",inline:"nearest"});search.setAttribute("aria-activedescendant",rows[at].id);' + LF +
    '}' + LF +
    'function go(i){const h=found[i].n.href;search.value="";closeHits();search.blur();location.hash=h;}' + LF +
    'search.oninput=()=>{' + LF +
    '  const q=search.value.trim().toLowerCase();if(!q)return closeHits();' + LF +
    '  const all=names.map((n,i)=>({n,i,s:score(n.low,q)})).filter(x=>x.s<9).sort((a,b)=>a.s-b.s||b.n.rank-a.n.rank||a.i-b.i);' + LF +
    '  found=all.slice(0,SIDE);hits.replaceChildren();' + LF +
    '  found.forEach((x,i)=>{' + LF +
    '    const li=put(el("li","",x.n.name),el("small","",x.n.kind+", "+x.n.more));li.id="hit-"+i;li.setAttribute("role","option");' + LF +
    '    li.onmousedown=v=>{v.preventDefault();go(i);};hits.append(li);' + LF +
    '  });' + LF +
    '  if(!found.length||all.length>SIDE){const li=el("li","note",found.length?(all.length-SIDE)+" more. Type more letters.":"No unit, class or area has this in its name.");li.setAttribute("role","presentation");hits.append(li);}' + LF +
    '  hits.hidden=false;search.setAttribute("aria-expanded","true");hits.scrollTop=0;mark(0);' + LF +
    '};' + LF +
    'search.onblur=closeHits;' + LF +
    'search.onkeydown=v=>{' + LF +
    '  if(v.key==="ArrowDown"||v.key==="ArrowUp"){v.preventDefault();if(!hits.hidden)mark(at+(v.key==="ArrowDown"?1:-1));}' + LF +
    '  else if(v.key==="Enter"){if(!hits.hidden&&at>=0)go(at);}' + LF +
    '  else if(v.key==="Escape"){search.value="";closeHits();search.blur();v.stopPropagation();}' + LF +
    '};' + LF +
    'document.addEventListener("keydown",v=>{' + LF +
    '  if(v.ctrlKey||v.altKey||v.metaKey||/^(INPUT|SELECT|TEXTAREA)$/.test(v.target.tagName))return;' + LF +
    '  if(v.key==="/"){v.preventDefault();search.focus();}' + LF +
    '  else if(v.key==="Escape")up();' + LF +
    '  else if(now.kind==="tour"&&(v.key==="ArrowLeft"||v.key==="ArrowRight")){const n=now.at+(v.key==="ArrowRight"?1:-1);if(n>=1&&n<=steps.length)location.hash="#tour="+n;}' + LF +
    '});' + LF +
    'window.addEventListener("hashchange",route);route();' + LF +
    '})();';

function ExplorerScript: string;
begin
  Result:= PAGE_SCRIPT;
end;

end.
