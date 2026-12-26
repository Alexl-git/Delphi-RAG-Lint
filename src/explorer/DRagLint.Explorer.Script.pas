unit DRagLint.Explorer.Script;

{ drag-lint 2.0 -- Project Explorer: the script of the page, as text.

  The address after '#' is the whole state: '#' the first map, #map=, #area=, #unit= with an optional &class= and &routine=, #tour=;
  &colour= chooses the measure of the map. The function route reads it and fills the page, so Back, bookmarks and the links of the tour need nothing of their own. }

interface

/// <summary>The script that makes the page clickable.</summary>
/// <returns>7-bit JavaScript without a script element around it and without '&lt;/script'.</returns>
/// <remarks>
/// It reads the elements 'explorer-data' (DRagLint.Explorer.Html.ExplorerPageData) and, when the first unit is opened,
/// 'explorer-routines' (ExplorerRoutineData), fetches nothing and writes
/// every text with textContent. It needs the element ids that DRagLint.Explorer.Page writes.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Explorer.Page.ExplorerPageHtml (DRagLint.Explorer.Page.pas)</para>
/// <para>Returns: PAGE_SCRIPT</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ExplorerScript: string;

implementation

const
  LF = #10;
  PAGE_SCRIPT =
    '"use strict";' + LF +
    '(function(){' + LF +
    'const $=id=>document.getElementById(id);' + LF +
    'const M=JSON.parse($("explorer-data").textContent),U=M.units,A=M.areas,MAPS=M.maps;' + LF +
    '/* the data in its short form, see ExplorerPageData */' + LF +
    'U.forEach(u=>{' + LF +
    '  if(u.path===undefined)u.path=M.root?M.root+u.id.replace(/\//g,"\\"):"";' + LF +
    '  u.classes=u.classes.map(c=>({name:c[0],kind:c[1]?"interface":"class",line:c[2],members:c[3],summary:c[4]}));' + LF +
    '});' + LF +
    'M.links=Array.from({length:M.links.length/5},(x,i)=>{const p=M.links.slice(i*5,i*5+5);return{from:p[0],to:p[1],uses:p[2],calls:p[3],line:p[4]};});' + LF +
    'const panel=$("panel"),guide=Array.from(panel.childNodes),view=$("view"),crumbs=$("crumbs"),tour=$("tour"),editor=$("editor");' + LF +
    'const search=$("search"),hits=$("hits"),stage=$("stage");' + LF +
    'const svgs=Array.from(document.querySelectorAll(".map")),steps=tour?Array.from(tour.querySelectorAll(".step")):[];' + LF +
    'const SIDE=30,LINES=100,LISTED=100,MANY=10;' + LF +
    '' + LF +
    '/* ---- small tools ---- */' + LF +
    'function el(tag,cls,text){const e=document.createElement(tag);if(cls)e.className=cls;if(text!==undefined)e.textContent=text;return e;}' + LF +
    'function put(parent,...kids){kids.forEach(k=>{if(k!==null&&k!==undefined)parent.append(k);});return parent;}' + LF +
    '/* a long name may break after a dot, a slash or an underscore, and before a capital letter */' + LF +
    'function soft(tag,cls,text){const e=el(tag,cls);text.split(/(?<=[.\/_])|(?<=[a-z])(?=[A-Z])/).forEach((p,i)=>{if(i)e.append(document.createElement("wbr"));e.append(p);});return e;}' + LF +
    'function link(text,href,cls){const a=soft("a",cls||"name",text);a.href=href;return a;}' + LF +
    'function button(text,cls,run){const b=el("button",cls,text);b.type="button";b.onclick=run;return b;}' + LF +
    'function big(n){return String(n).replace(/\B(?=(\d{3})+$)/g,",");}' + LF +
    'function num(n,one,many){return big(n)+" "+(n===1?one:many||one+"s");}' + LF +
    '/* an area name can say little: its folder is the tip */' + LF +
    'function areaLink(a){const l=link(A[a].name,areaRef(a));if(A[a].folder!==".")l.title="Folder "+A[a].folder;return l;}' + LF +
    'const enc=s=>encodeURIComponent(s).replace(/%2F/g,"/");' + LF +
    'const unitRef=u=>"#unit="+enc(U[u].id),areaRef=a=>"#area="+enc(A[a].id),mapRef=m=>m?"#"+svgs[m].id:"#";' + LF +
    'const classRef=(u,c)=>unitRef(u)+"&class="+enc(c.name);' + LF +
    'const codeRef=i=>{const r=routines().all[i];return (r.cls?classRef(r.unit,r.cls):unitRef(r.unit))+"&routine="+enc(r.key);};' + LF +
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
    '/* ---- routines: unpacked when the first unit is opened, see ExplorerRoutineData ---- */' + LF +
    'let code=null;' + LF +
    'function routines(){' + LF +
    '  if(code)return code;' + LF +
    '  const all=[],of=[],n36=s=>s==="-"?-1:parseInt(s,36);' + LF +
    '  JSON.parse($("explorer-routines").textContent).forEach((x,unit)=>{' + LF +
    '    const mine=[];of.push(mine);if(!x)return;' + LF +
    '    const part=x.slice(0,5).map(t=>t.split(" ")),calls=x[5].split(","),seen=new Map();let run=0,at=0,cls=null,line=0;' + LF +
    '    part[0].forEach((name,i)=>{' + LF +
    '      if(!run){const c=n36(part[1][at]);cls=c<0?null:U[unit].classes[c];run=n36(part[1][at+1]);at+=2;}' + LF +
    '      run--;line+=parseInt(part[2][i],36);' + LF +
    '      const same=(cls?cls.name:"")+"|"+name,k=(seen.get(same)||0)+1;seen.set(same,k);let to=all.length;' + LF +
    '      const r={at:to,unit,cls,name,key:k>1?name+"~"+k:name,line,body:n36(part[3][i]),points:n36(part[4][i]),callers:[],calls:calls[i]?calls[i].split(" ").map(d=>to+=parseInt(d,36)):[]};' + LF +
    '      mine.push(r);all.push(r);' + LF +
    '    });' + LF +
    '  });' + LF +
    '  all.forEach(r=>r.calls.forEach(t=>all[t].callers.push(r.at)));' + LF +
    '  return code={all,of};' + LF +
    '}' + LF +
    'function fullName(r){return (r.cls?r.cls.name+".":"")+r.name;}' + LF +
    'function size(r){return r.points<0?"no body":num(r.body,"line")+(r.points?", "+num(r.points,"decision point"):"");}' + LF +
    'function codeRow(i,name){' + LF +
    '  const r=routines().all[i];' + LF +
    '  return put(el("li"),link(name||fullName(r),codeRef(i)),name?el("small","","called by "+r.callers.length+", calls "+r.calls.length+", "+size(r)):soft("small","",U[r.unit].name));' + LF +
    '}' + LF +
    '' + LF +
    '/* ---- measures: what the map can be coloured by. of gives the number for the colour, the text, and a shorter text for a box when the first is too long.' + LF +
    '   m of a unit = lines, routines, complex routines, findings, covered lines, counted lines, changes, authors ---- */' + LF +
    'const total=(us,k)=>us.reduce((n,u)=>n+U[u].m[k],0),short=v=>v>=10||v===Math.round(v)?big(Math.round(v)):v.toFixed(1);' + LF +
    'const upTo=(s,end)=>s.map((n,i)=>(i?"to ":"up to ")+big(n)+end).concat("more");' + LF +
    'const MEASURES={' + LF +
    '  size:{name:"Size",of:us=>[total(us,0),num(total(us,0),"line")],area:[2000,10000,25000,50000],unit:[200,500,1000,3000],label:s=>upTo(s,""),head:"Lines",' + LF +
    '    why:"All lines of the files, comments and blank lines too. A large area takes longest to learn.",top:"Largest units",rank:u=>U[u].m[0],say:u=>num(U[u].m[0],"line")},' + LF +
    '  complexity:{name:"Complexity",of:us=>{const n=total(us,1),c=total(us,2);return n?[100*c/n,short(100*c/n)+"% of "+num(n,"routine")+" complex"]:[null,"no routines"];},area:[2,5,10,20],label:s=>upTo(s,"%"),head:"Complex routines",' + LF +
    '    why:"The share of routines with more than "+MANY+" decision points. A decision point is a place where the code can go two ways: if, case, loop, and, or. Many of them in one routine make it hard to change and to test."},' + LF +
    '  findings:{name:"Lint findings",of:us=>{const n=total(us,3),l=total(us,0);const d=short(1000*n/l)+" per 1,000 lines";return l?[1000*n/l,n?num(n,"finding")+", "+d:"no findings",n?d:"no findings"]:[null,"no lines"];},area:[5,20,50,100],label:s=>upTo(s,""),head:"Findings per 1,000 lines",' + LF +
    '    why:"What drag-lint lint-all reported, for each 1,000 lines, so that a large area is not marked for its size alone.",top:"Units with most findings",rank:u=>U[u].m[3],say:u=>num(U[u].m[3],"finding")},' + LF +
    '  coverage:{name:"Test coverage",of:us=>{const n=total(us,5),c=total(us,4);return n?[100-100*c/n,Math.floor(100*c/n)+"% of "+num(n,"line")+" tested"]:[null,"not in the report"];},area:[20,40,60,80],label:()=>["80% or more","60 to 80%","40 to 60%","20 to 40%","less"],head:"Lines that the tests ran",' + LF +
    '    why:"From the coverage report that was imported. A strong colour means that the tests run little of the code. A dashed box is not in the report.",top:"Units with most untested lines",rank:u=>U[u].m[5]-U[u].m[4],say:u=>num(U[u].m[5]-U[u].m[4],"line")},' + LF +
    '  changes:{name:"Changes",of:us=>{const n=total(us,6);return [n/us.length,us.length>1?short(n/us.length)+" changes a unit":num(n,"change")];},area:[1,3,8,20],label:s=>upTo(s,""),head:"Changes a unit",' + LF +
    '    why:"How often a commit changed a file since "+M.has.changes+", as the average of the units. Code that changes often is worth good tests. Merges and commits with more than 40 files are not counted.",top:"Units changed most often",rank:u=>U[u].m[6],say:u=>num(U[u].m[6],"change")},' + LF +
    '  owners:{name:"Authors",of:us=>{const k=us.filter(u=>U[u].m[7]>0),n=total(k,7)/k.length;return k.length?[-n,us.length>1?short(n)+(n===1?" author a unit":" authors a unit"):num(n,"author")]:[null,"no commits"];},area:[-4,-3,-2,-1.5],label:()=>["4 or more","3 to 4","2 to 3","1.5 to 2","fewer"],head:"Authors a unit",' + LF +
    '    why:"How many people changed a file, as the average of the units. A strong colour means that few people know the code from changing it: units at risk, not a measure of people. Who read or reviewed the code is not in the history.",top:"Most used units with one author",rank:u=>U[u].m[7]===1?U[u].users+1:0,say:u=>"used by "+big(U[u].users)}' + LF +
    '};' + LF +
    'const colour=$("colour"),legend=$("legend");' + LF +
    'function step(v,limits){if(v===null)return"n";const i=limits.findIndex(n=>v<=n);return i<0?limits.length:i;}' + LF +
    'function swatch(k){return el("span","sw q"+k);}' + LF +
    'function unitsOf(b){return [].concat(...b.areas.map(a=>A[a].units));}' + LF +
    '/* communities: an area made by the split of a folder by uses and calls (its id starts with #) is one group; a box takes the group of its first such area */' + LF +
    'const comm=$("comm"),GROUPS=A.map((a,i)=>a.id.indexOf("#")>=0?i:-1).filter(i=>i>=0);' + LF +
    'function groupOf(b){const k=b.areas.map(a=>GROUPS.indexOf(a)).find(i=>i>=0);return k===undefined?-1:k;}' + LF +
    'function paintBoxes(svg,m){' + LF +
    '  const x=MEASURES[colour.value];' + LF +
    '  svg.querySelectorAll(".box").forEach(g=>{' + LF +
    '    const note=g.querySelector(".note");if(note.dataset.old===undefined)note.dataset.old=note.textContent;' + LF +
    '    g.classList.remove("q0","q1","q2","q3","q4","qn","cn",...GROUPS.map((n,i)=>"c"+i));note.textContent=note.dataset.old;' + LF +
    '    if(comm.checked){const k=groupOf(m.boxes[+g.dataset.b]);g.classList.add(k<0?"cn":"c"+k%8);note.textContent=k<0?"folder":"group "+(k+1);return;}' + LF +
    '    if(!x)return;' + LF +
    '    const r=x.of(unitsOf(m.boxes[+g.dataset.b]));g.classList.add("q"+step(r[0],x.area));note.textContent=r[2]||r[1];' + LF +
    '  });' + LF +
    '}' + LF +
    'function showLegend(){' + LF +
    '  if(comm.checked){legend.hidden=false;legend.replaceChildren(el("b","","Communities"),...[...Array(Math.min(GROUPS.length,8)).keys()].map(i=>put(el("span"),el("span","sw c"+i),"group "+(i+1)+(GROUPS.length>8&&i===7?" and more":""))),put(el("span"),put(el("span","sw cn"),""),"folder, not split"));return;}' + LF +
    '  const x=MEASURES[colour.value];legend.hidden=!x;if(!x)return;' + LF +
    '  legend.replaceChildren(el("b","",x.head),...x.label(x.area).map((t,i)=>put(el("span"),swatch(i),t)));' + LF +
    '}' + LF +
    '/* all measures of some units, as a small table */' + LF +
    'function facts(us){' + LF +
    '  const t=el("div","facts");Array.from(colour.options).forEach(o=>{if(o.value)put(t,el("span","",MEASURES[o.value].name),el("span","",MEASURES[o.value].of(us)[1]));});' + LF +
    '  return [el("h3","","Measures"),t];' + LF +
    '}' + LF +
    'function aboutColour(){' + LF +
    '  const x=MEASURES[colour.value];if(!x)return [];' + LF +
    '  const out=[el("h2","","Colour: "+x.name.toLowerCase()),el("p","",x.why)];' + LF +
    '  if(x.rank){const us=U.map((u,i)=>i).filter(u=>x.rank(u)>0).sort((a,b)=>x.rank(b)-x.rank(a)||a-b);if(us.length)out.push(el("h3","",x.top),list(us.slice(0,5),u=>put(el("li"),el("span","n",x.say(u)),link(U[u].name,unitRef(u))),5));}' + LF +
    '  else out.push(el("h3","","Routines with most decision points"),list(routines().all.slice().sort((a,b)=>b.points-a.points||a.at-b.at).slice(0,5),r=>put(el("li"),el("span","n",big(r.points)),link(fullName(r),codeRef(r.at)),el("small","muted"," "+U[r.unit].name)),5));' + LF +
    '  return out;' + LF +
    '}' + LF +
    'function recolour(){' + LF +
    '  const bare=location.hash.slice(1).split("&").filter(p=>p&&!p.startsWith("colour=")&&p!=="communities");if(colour.value)bare.push("colour="+colour.value);if(comm.checked)bare.push("communities");' + LF +
    '  try{history.replaceState(null,"","#"+bare.join("&"));}catch(e){}' + LF +
    '  showLegend();paintBoxes(svgOf(),MAPS[now.at]);if(picked&&picked.box!==undefined)pickBox(picked.box);else unpick();' + LF +
    '}' + LF +
    'colour.onchange=()=>{comm.checked=false;recolour();};' + LF +
    'comm.onchange=()=>{if(comm.checked)colour.value="";recolour();};' + LF +
    '' + LF +
    '/* ---- state ---- */' + LF +
    'let now={kind:"",at:0},lastStep=0,picked=null,first=true,wanted=null;' + LF +
    '' + LF +
    'function setPanel(nodes){panel.hidden=false;panel.replaceChildren(...nodes.filter(n=>n));panel.scrollTop=0;}' + LF +
    '/* the wiki page of an area, unit or class, when the page was written for a wiki */' + LF +
    'const WL=(()=>{const e=$("wiki-links");return e?JSON.parse(e.textContent):{};})();' + LF +
    'function wiki(key){return WL[key]?put(el("div","act"),link("Read in the wiki",WL[key],"btn")):null;}' + LF +
    'function showGuide(){panel.hidden=false;panel.replaceChildren(...aboutColour(),...(colour.value?[]:guide));panel.scrollTop=0;}' + LF +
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
    '  nodes.push(...facts(unitsOf(x)));' + LF +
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
    '  showLegend();paintBoxes(svgs[k],MAPS[k]);' + LF +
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
    '  const x=A[a],classes=sumOf(x.units,u=>U[u].classes.length),mid=column("",null,"mid"),by=MEASURES[colour.value];' + LF +
    '  put(mid,el("h2","",x.name),el("p","muted",num(x.units.length,"unit")+", most used first"),list(x.units,u=>{' + LF +
    '    const li=unitRow(u);if(by){const r=by.of([u]);li.append(put(el("small"),swatch(step(r[0],by.unit||by.area)),r[1]));}if(U[u].summary)li.append(summary(U[u],"small"));return li;' + LF +
    '  },LISTED));' + LF +
    '  view.replaceChildren(put(el("div","cols"),areaSide("Used by",areaUsers[a],"No other area uses it."),mid,areaSide("Uses",areaUses[a],"It uses no other area.")));' + LF +
    '  setPanel([title(x.name,"Area, "+num(x.units.length,"unit")+", "+num(classes,"class","classes")),' + LF +
    '    put(el("div","act"),link("Show on the map",mapRef(homeMap[a]),"btn")),wiki("area="+x.id),' + LF +
    '    ...facts(x.units),el("h3","","Folder"),el("p","name",x.folder==="."?"The top folder":x.folder),' + LF +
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
    'function classRow(u,c){' + LF +
    '  const li=el("li");put(li,el("span","n",num(c.members,"member")),link(c.name,classRef(u,c)));' + LF +
    '  if(c.kind!=="class")li.append(el("span","tag",c.kind));' + LF +
    '  return put(li,summary(c,"small"));' + LF +
    '}' + LF +
    'function showUnit(u){' + LF +
    '  const x=U[u],mid=column("",null,"mid"),free=routines().of[u].filter(r=>!r.cls);' + LF +
    '  put(mid,el("h2","",x.name),summary(x));' + LF +
    '  if(x.classes.length||!free.length)put(mid,el("h3","",x.classes.length?"Classes and interfaces ("+x.classes.length+")":"No classes, interfaces or routines"));' + LF +
    '  if(x.classes.length)mid.append(list(x.classes,c=>classRow(u,c),SIDE));' + LF +
    '  if(free.length)put(mid,el("h3","","Routines outside these classes ("+free.length+")"),list(free,r=>codeRow(r.at,r.name),SIDE));' + LF +
    '  view.replaceChildren(put(el("div","cols"),unitSide("Used by",users[u],l=>l.from,"No unit of this project uses it."),mid,unitSide("Uses",uses[u],l=>l.to,"It uses no other unit of this project.")));' + LF +
    '  setPanel([title(x.name,"Unit, used by "+x.users+", uses "+sumOf(uses[u],l=>l.uses?1:0)),summary(x)||el("p","muted","No summary in the source."),' + LF +
    '    put(el("div","act"),source(u,x.line,"Open the source","btn main")),wiki("unit="+x.id),...facts([u]),el("h3","","Area"),put(el("p"),areaLink(x.area)),el("h3","","File"),el("p","name",x.id),el("h3","","Charts"),' + LF +
    '    charts(x.name,[["deps","Dependencies of this unit"]])||el("p","muted","None for this name.")]);' + LF +
    '}' + LF +
    '' + LF +
    '/* ---- one class, one routine ---- */' + LF +
    'const CERTAIN="Only calls that the index is certain of. A call through an interface or a virtual method is shown at the routine that is declared there; an event that a form fires is not shown.";' + LF +
    '/* the classes (or units) at the other end of the calls, with the number of their routines */' + LF +
    'function ownerSide(head,ends,none){' + LF +
    '  const by=new Map(),all=routines().all;' + LF +
    '  ends.forEach(i=>{const r=all[i],k=r.unit+"|"+(r.cls?r.cls.name:"");if(!by.has(k))by.set(k,{r,n:0});by.get(k).n++;});' + LF +
    '  const rows=Array.from(by.values()).sort((a,b)=>b.n-a.n||a.r.at-b.r.at);' + LF +
    '  return column(head,rows.length?list(rows,x=>put(el("li"),el("span","n",num(x.n,"routine")),link(x.r.cls?x.r.cls.name:U[x.r.unit].name,x.r.cls?classRef(x.r.unit,x.r.cls):unitRef(x.r.unit)),' + LF +
    '    x.r.cls?soft("small","",U[x.r.unit].name):el("small","","routines outside classes")),SIDE):el("p","muted",none));' + LF +
    '}' + LF +
    'function showClass(u,c){' + LF +
    '  const mine=routines().of[u].filter(r=>r.cls===c),own=new Set(mine.map(r=>r.at)),mid=column("",null,"mid"),x=U[u];' + LF +
    '  const ends=k=>Array.from(new Set([].concat(...mine.map(r=>r[k])))).filter(i=>!own.has(i));' + LF +
    '  put(mid,el("h2","",c.name),summary(c),el("h3","",mine.length?"Routines ("+mine.length+")":"No routines"));' + LF +
    '  if(mine.length)mid.append(list(mine,r=>codeRow(r.at,r.name),LISTED));' + LF +
    '  view.replaceChildren(put(el("div","cols"),ownerSide("Called from",ends("callers"),"No certain call from outside."),mid,ownerSide("Calls",ends("calls"),"It calls nothing else of this project.")));' + LF +
    '  setPanel([title(c.name,(c.kind==="interface"?"Interface":"Class")+", "+num(c.members,"member")),summary(c)||el("p","muted","No DocInsight summary in the source."),' + LF +
    '    put(el("div","act"),source(u,c.line,"Open the source","btn main")),wiki("unit="+x.id+"&class="+c.name),el("h3","","Unit"),put(el("p"),link(x.name,unitRef(u))),el("p","muted name",x.id+", line "+c.line),el("h3","","About the calls"),el("p","muted",CERTAIN),el("h3","","Charts"),' + LF +
    '    charts(x.name+"."+c.name,[["class-surface","What it offers"],["hierarchy","Ancestors and descendants"],["class-diagram","Class diagram"]])||el("p","muted","None for this name.")]);' + LF +
    '}' + LF +
    'function callSide(head,ends,none){' + LF +
    '  return column(head+(ends.length?" "+num(ends.length,"routine"):""),ends.length?list(ends,i=>codeRow(i),SIDE):el("p","muted",none));' + LF +
    '}' + LF +
    'function showRoutine(r){' + LF +
    '  const u=r.unit,x=U[u],mid=column("",null,"mid"),t=el("div","facts");' + LF +
    '  put(t,el("span","","Body"),el("span","",r.points<0?"none here":num(r.body,"line")));' + LF +
    '  if(r.points>=0)put(t,el("span","","Decision points"),el("span","",big(r.points)+(r.points>MANY?", more than "+MANY+": hard to test":"")));' + LF +
    '  put(t,el("span","","Called by"),el("span","",num(r.callers.length,"routine")),el("span","","Calls"),el("span","",num(r.calls.length,"routine")));' + LF +
    '  put(mid,el("h2","",fullName(r)),put(el("p","muted",r.cls?"In class ":"In unit "),r.cls?link(r.cls.name,classRef(u,r.cls)):link(x.name,unitRef(u))),t,el("p","muted","Select a routine on either side to go one step further."));' + LF +
    '  view.replaceChildren(put(el("div","cols"),callSide("Called by",r.callers,"No certain call in this project."),mid,callSide("Calls",r.calls,"It calls no routine of this project.")));' + LF +
    '  setPanel([title(r.name,"Routine"),put(el("div","act"),source(u,r.line,"Open the source","btn main")),el("h3","","Unit"),put(el("p"),link(x.name,unitRef(u))),el("p","muted name",x.id+", line "+r.line),' + LF +
    '    el("h3","","About the calls"),el("p","muted",CERTAIN),el("h3","","Charts"),' + LF +
    '    charts(x.name+"."+fullName(r),[["butterfly","Callers and calls in one picture"],["who-calls","All callers, step by step"],["control-flow","Ways through the routine"]])||el("p","muted","None for this name.")]);' + LF +
    '}' + LF +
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
    '  if(p.colour!==undefined&&MEASURES[p.colour]&&Array.from(colour.options).some(o=>o.value===p.colour))colour.value=p.colour;' + LF +
    '  comm.checked=location.hash.slice(1).split("&").includes("communities");' + LF +
    '  if(p.unit!==undefined&&unitOf.has(p.unit)){' + LF +
    '    const at=unitOf.get(p.unit),cls=U[at].classes.find(c=>c.name===p.class);' + LF +
    '    return{kind:"unit",at,cls,code:p.routine===undefined?undefined:routines().of[at].find(r=>r.key===p.routine&&r.cls===(cls||null))};' + LF +
    '  }' + LF +
    '  if(p.area!==undefined&&areaOf.has(p.area))return{kind:"area",at:areaOf.get(p.area)};' + LF +
    '  if(p.tour!==undefined&&steps.length)return{kind:"tour",at:Math.min(steps.length,Math.max(1,parseInt(p.tour,10)||1))};' + LF +
    '  const k=svgs.findIndex(s=>"#"+s.id===location.hash.split("&")[0]);return{kind:"map",at:Math.max(0,k)};' + LF +
    '}' + LF +
    'function route(){' + LF +
    '  now=read();picked=null;closeHits();' + LF +
    '  const t=now.kind;$("map").hidden=t!=="map";view.hidden=t!=="area"&&t!=="unit";if(tour&&t!=="tour")tour.classList.remove("on");' + LF +
    '  let way;' + LF +
    '  if(t==="unit"){const x=U[now.at];const c=now.cls,r=now.code;if(r)showRoutine(r);else if(c)showClass(now.at,c);else showUnit(now.at);' + LF +
    '    way=mapTrail(homeMap[x.area]).concat([[A[x.area].name,areaRef(x.area)],[x.name,c||r?unitRef(now.at):null]]);if(c)way.push([c.name,r?classRef(now.at,c):null]);if(r)way.push([r.name,null]);}' + LF +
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
    '  if(now.kind==="unit")location.hash=now.code&&now.cls?classRef(now.at,now.cls):now.cls||now.code?unitRef(now.at):areaRef(U[now.at].area);' + LF +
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
    '/* routines come after units and classes that fit as well; they are added when the search is used first */' + LF +
    'let wide=false;' + LF +
    'function widen(){if(wide)return;wide=true;routines().all.forEach(r=>names.push({name:r.name,kind:"routine",rank:r.callers.length,href:null,at:r.at,late:.5,low:r.name.toLowerCase(),more:(r.cls?r.cls.name+", ":"")+U[r.unit].name}));}' + LF +
    'let found=[],at=-1;' + LF +
    'function score(low,q){if(low===q)return 0;if(low.startsWith(q))return 1;if(low.includes("."+q)||/^[ti]/.test(low)&&low.startsWith(q,1))return 2;return low.includes(q)?3:9;}' + LF +
    'function closeHits(){hits.hidden=true;search.setAttribute("aria-expanded","false");search.removeAttribute("aria-activedescendant");at=-1;}' + LF +
    'function mark(i){' + LF +
    '  const rows=hits.querySelectorAll("[role=option]");if(!rows.length)return;' + LF +
    '  at=(i+rows.length)%rows.length;rows.forEach((r,k)=>{r.classList.toggle("on",k===at);r.setAttribute("aria-selected",k===at);});' + LF +
    '  rows[at].scrollIntoView({block:"nearest",inline:"nearest"});search.setAttribute("aria-activedescendant",rows[at].id);' + LF +
    '}' + LF +
    'function go(i){const n=found[i].n,h=n.href||codeRef(n.at);search.value="";closeHits();search.blur();location.hash=h;}' + LF +
    'search.oninput=()=>{' + LF +
    '  const q=search.value.trim().toLowerCase();if(!q)return closeHits();' + LF +
    '  widen();const all=names.map((n,i)=>({n,i,s:score(n.low,q)+(n.late||0)})).filter(x=>x.s<9).sort((a,b)=>a.s-b.s||b.n.rank-a.n.rank||a.i-b.i);' + LF +
    '  found=all.slice(0,SIDE);hits.replaceChildren();' + LF +
    '  found.forEach((x,i)=>{' + LF +
    '    const li=put(el("li","",x.n.name),el("small","",x.n.kind+", "+x.n.more));li.id="hit-"+i;li.setAttribute("role","option");' + LF +
    '    li.onmousedown=v=>{v.preventDefault();go(i);};hits.append(li);' + LF +
    '  });' + LF +
    '  if(!found.length||all.length>SIDE){const li=el("li","note",found.length?(all.length-SIDE)+" more. Type more letters.":"No unit, class, routine or area has this in its name.");li.setAttribute("role","presentation");hits.append(li);}' + LF +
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
