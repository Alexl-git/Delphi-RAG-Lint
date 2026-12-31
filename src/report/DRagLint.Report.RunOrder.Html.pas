unit DRagLint.Report.RunOrder.Html;

{ drag-lint 2.14 -- lane STARTEND314: run-order as two linked pages, "Program start" and "Program end": the chart, the graph and
  the text. Pure: the report in, one HTML text out. Works without its script; the script only switches the views, filters and
  swaps the link target for another editor, as the page of metrics --repair-order does. }

interface

uses
  DRagLint.Report.RunOrder, DRagLint.Report.RunOrder.Text;

/// <summary>One side of the report as one HTML document.</summary>
/// <param name="pReport">The report.</param>
/// <param name="pSide">Program start or program end.</param>
/// <param name="pOtherPage">The file name of the page with the other side, for the link in the head.</param>
/// <returns>Style and script are inside and nothing is fetched. It follows the light or dark setting of the reader.</returns>
/// <remarks>Every unit, class and line is a draglint:// link: it opens the place in RAD Studio, from a browser and inside the IDE.</remarks>
function RunOrderHtml(const pReport: TRunOrderReport; pSide: TRunOrderSide; const pOtherPage: string): string;

implementation

uses
  System.SysUtils, DRagLint.Charts.Text, DRagLint.Site.Html, DRagLint.Report.RunOrder.Code;

const
  LF = #10;
  CELL = 16;
  CELLS_PER_ROW = 60;
  ROW_HEIGHT = 30;
  BOX_HEIGHT = 24;
  STEP_LEFT = 10;
  STEP_WIDTH = 380;
  ACTION_LEFT = 430;
  ACTION_WIDTH = 330;
  INNER_LEFT = 800;
  INNER_WIDTH = 330;
  GRAPH_WIDTH = 1140;
  MAX_ACTIONS = 6;
  MAX_INNER = 3;
  CHARS_PER_BOX = 50;
  STEP_CHARS = 58;
  DOTS = '...';
  CELL_GAP = 4;
  MARGIN = 4;
  TEXT_LEFT = 8;
  TEXT_BASE = 16;
  ARROW_LEFT = 20;
  BEND = 25;
  KIND_TEXTS: array [TRunStepKind] of string = ('Windows and RTL', 'class constructor', 'initialization', 'main block', 'Application.Run',
    'exit procedure', 'finalization', 'release of unit variables', 'class destructor');

  PAGE_STYLE =
    ':root{color-scheme:light dark;--bg:#f4f6f9;--card:#fff;--ink:#1b2430;--muted:#566274;--line:#c3ccd8;--soft:#e9edf3;--accent:#1d5fc2;--onaccent:#fff;--risk:#c0271d;' +
    '--k0:#dfe4ea;--k1:#d9d2f3;--k2:#cfe3fb;--k3:#cdeed6;--k4:#a9e0b8;--k5:#fbe3b8;--k6:#cfe3fb;--k7:#f7d3e4;--k8:#d9d2f3}' + LF +
    '@media (prefers-color-scheme:dark){:root{--bg:#12161c;--card:#1c232d;--ink:#e5e9ef;--muted:#a0acbb;--line:#46546a;--soft:#222a35;--accent:#82b1ff;--onaccent:#0d1726;--risk:#ff8a80;' +
    '--k0:#333d4a;--k1:#43396b;--k2:#1f4470;--k3:#1f5232;--k4:#2b7044;--k5:#6a4d14;--k6:#1f4470;--k7:#6b2c4b;--k8:#43396b}}' + LF +
    '*{box-sizing:border-box}[hidden]{display:none!important}' + LF +
    'body{margin:0;background:var(--bg);color:var(--ink);font:14px/1.45 "Segoe UI",system-ui,sans-serif}' + LF +
    'h1{font-size:19px;margin:0;line-height:1.2}h2{font-size:16px;margin:0 0 6px}p{margin:4px 0}.muted{color:var(--muted)}' + LF +
    'a{color:var(--accent);text-decoration:none}a:hover{text-decoration:underline}:focus-visible{outline:2px solid var(--accent);outline-offset:2px}' + LF +
    'button,select,input{font:inherit;color:inherit}' + LF +
    'header{display:flex;flex-wrap:wrap;align-items:center;gap:8px 20px;padding:10px 20px;background:var(--card);border-bottom:1px solid var(--line)}' + LF +
    '#tools{display:none;flex:1;flex-wrap:wrap;align-items:center;gap:8px 20px;justify-content:flex-end}.js #tools{display:flex}' + LF +
    '#tabs{display:flex;border:1px solid var(--line);border-radius:6px;overflow:hidden}#tabs button{padding:5px 14px;border:0;background:none;cursor:pointer}' +
    '#tabs button[aria-pressed=true]{background:var(--accent);color:var(--onaccent);font-weight:600}' + LF +
    '#find,#editor{padding:5px 10px;border:1px solid var(--line);border-radius:6px;background:var(--bg)}' + LF +
    'section{margin:14px 20px;padding:12px 16px;background:var(--card);border:1px solid var(--line);border-radius:8px;overflow-x:auto}' + LF +
    'ol{margin:0;padding:0;list-style:none}ol.steps>li{padding:5px 8px 5px 10px;margin:4px 0;border-left:6px solid var(--line);overflow-wrap:anywhere}' + LF +
    'ol.steps ul{margin:2px 0 2px 34px;padding:0;list-style:none;font-size:13px}ol.steps ul ul{margin-left:22px;color:var(--muted)}.n{display:inline-block;min-width:42px;color:var(--muted)}' + LF +
    '.mark{color:var(--risk)}.note{color:var(--muted);font-weight:600}.place{font:12px/1.5 Consolas,monospace}.legend{display:flex;flex-wrap:wrap;gap:4px 18px;margin:8px 0}.legend i{display:inline-block;width:14px;height:14px;' +
    'border:1px solid var(--line);vertical-align:-2px;margin-right:6px}' + LF +
    'svg text{fill:var(--ink);font:12px "Segoe UI",system-ui,sans-serif}svg a:hover rect{stroke:var(--accent);stroke-width:2}svg path{fill:none;stroke:var(--line)}' +
    'svg rect{stroke:var(--line)}svg rect.risk{stroke:var(--risk);stroke-width:2.5}svg rect.hint{stroke:var(--ink);stroke-width:1.5;stroke-dasharray:3 2}rect.act{fill:var(--card)}' + LF +
    'rect.k0{fill:var(--k0)}rect.k1{fill:var(--k1)}rect.k2{fill:var(--k2)}rect.k3{fill:var(--k3)}rect.k4{fill:var(--k4)}rect.k5{fill:var(--k5)}rect.k6{fill:var(--k6)}rect.k7{fill:var(--k7)}rect.k8{fill:var(--k8)}' + LF +
    'i.k0{background:var(--k0)}i.k1{background:var(--k1)}i.k2{background:var(--k2)}i.k3{background:var(--k3)}i.k4{background:var(--k4)}i.k5{background:var(--k5)}i.k6{background:var(--k6)}i.k7{background:var(--k7)}i.k8{background:var(--k8)}' + LF +
    'ol.steps>li.k0{border-color:var(--k0)}li.k1,li.k8{border-color:var(--k1)!important}li.k2,li.k6{border-color:var(--k2)!important}li.k3{border-color:var(--k3)!important}li.k4{border-color:var(--k4)!important}' +
    'li.k5{border-color:var(--k5)!important}li.k7{border-color:var(--k7)!important}';

  PAGE_SCRIPT =
    '(()=>{const $=i=>document.getElementById(i),tabs=[...document.querySelectorAll("#tabs button")],find=$("find"),own=$("own"),editor=$("editor");' + LF +
    'const show=id=>tabs.forEach(t=>{const on=t.dataset.v===id;t.setAttribute("aria-pressed",on);$(t.dataset.v).hidden=!on;});' + LF +
    'tabs.forEach(t=>t.onclick=()=>show(t.dataset.v));show(["chart","text"].find(v=>location.hash==="#"+v)||"graph");' + LF +
    'const filter=()=>{const q=find.value.trim().toLowerCase();document.querySelectorAll("ol.steps>li").forEach(e=>{e.hidden=(own.checked&&e.dataset.o==="0")||(q!==""&&!e.dataset.k.includes(q));});' +
    'if(q!=="")show("text");};find.oninput=filter;own.onchange=filter;filter();' + LF +
    'const links=[...document.querySelectorAll("a.src")];links.forEach(a=>{a.dataset.h=a.getAttribute("href");});' + LF +
    'const place=()=>links.forEach(a=>{const u=new URL(a.dataset.h).searchParams;a.setAttribute("href",editor.value==="vscode"?"vscode://file/"+encodeURI(u.get("file").replace(/\\/g,"/"))+":"+u.get("line"):a.dataset.h);});' + LF +
    'try{if(localStorage.getItem("drag-lint-editor")==="VS Code"){editor.value="vscode";place();}}catch(e){}' + LF +
    'editor.onchange=()=>{place();try{localStorage.setItem("drag-lint-editor",editor.selectedOptions[0].text);}catch(e){}};' + LF +
    '})();';

type
  { Writes one page. }
  TRunOrderPage = class
  strict private
    FReport: TRunOrderReport;
    FSide: TRunOrderSide;
    FSteps: TArray<TRunStep>;
    FText: TStringBuilder;
    procedure AddHead(const pOtherPage: string);
    procedure AddMarks(pWarnings: Boolean; const pId, pTitle: string);
    class function FrameOf(const pStep: TRunStep): string; static;
    procedure AddLegend;
    procedure AddChart;
    procedure AddGraph;
    procedure AddActions(const pActions: TArray<TRunAction>; pLeftOut: Integer);
    procedure AddSteps;
    procedure AddLimits;
    procedure Box(const pFile: string; pLine, pLeft, pTop, pWidth, pChars: Integer; const pClass, pText, pTip: string);
  public
    constructor Create(const pReport: TRunOrderReport; pSide: TRunOrderSide);
    destructor Destroy; override;
    function Build(const pOtherPage: string): string;
  end;

function Linked(const pFile: string; pLine: Integer; const pText: string): string;
begin
  if pFile = '' then Exit(HtmlEscape(pText));
  Result:= '<a class="src" href="' + RowHref(pFile, if pLine > 0 then pLine else 1) + '" title="' + HtmlEscape(Format('%s(%d)', [pFile, pLine])) + '">' +
    HtmlEscape(pText) + '</a>';
end;

function PlaceLink(const pFile: string; pLine: Integer): string;
begin
  Result:= if pFile = '' then '' else ' <span class="place">' + Linked(pFile, pLine, Format('%s(%d)', [ExtractFileName(pFile), pLine])) + '</span>';
end;

function Cut(const pText: string; pMax: Integer): string;
begin
  Result:= if Length(pText) > pMax then Copy(pText, 1, pMax - Length(DOTS)) + DOTS else pText;
end;

constructor TRunOrderPage.Create(const pReport: TRunOrderReport; pSide: TRunOrderSide);
begin
  inherited Create;
  FReport:= pReport;
  FSide:= pSide;
  FSteps:= if pSide = rsStart then pReport.StartSteps else pReport.EndSteps;
  FText:= TStringBuilder.Create;
end;

destructor TRunOrderPage.Destroy;
begin
  FText.Free;
  inherited Destroy;
end;

procedure TRunOrderPage.AddHead(const pOtherPage: string);
var
  Warnings, Notes: Integer;
begin
  CountMarks(FSteps, Warnings, Notes);
  var Name: string:= HtmlEscape(ChangeFileExt(ExtractFileName(FReport.ProgramFile), ''));
  var Title: string:= SideTitle(FSide);
  var Other: string:= SideTitle(if FSide = rsStart then rsEnd else rsStart);
  FText.Append('<!DOCTYPE html>' + LF + '<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">' + LF);
  FText.Append('<meta http-equiv="Content-Security-Policy" content="default-src ''none''; style-src ''unsafe-inline''; script-src ''unsafe-inline''">' + LF);
  FText.Append('<title>').Append(Title).Append(' - ').Append(Name).Append('</title>' + LF + '<style>' + LF + PAGE_STYLE + LF + '</style>' + LF);
  FText.Append('<script>document.documentElement.className="js"</script></head>' + LF + '<body>' + LF);
  FText.AppendFormat('<header><div><h1>%s: %s</h1><p class="muted">%s, %s%s; %d units, %d without source, %d steps, %d warning(s), %d note(s)</p></div>' + LF,
    [Title, Linked(FReport.ProgramFile, 1, ChangeFileExt(ExtractFileName(FReport.ProgramFile), '')), HtmlEscape(FReport.Platform_), HtmlEscape(FReport.Config),
    if FReport.Defines = nil then '' else ', ' + HtmlEscape(string.Join(';', FReport.Defines)), Length(FReport.UnitNames), Length(FReport.WithoutSource), Length(FSteps), Warnings, Notes]);
  FText.AppendFormat('<p><a id="other" href="%s">%s</a></p>' + LF, [HtmlEscape(pOtherPage), Other]);
  FText.Append('<div id="tools"><div id="tabs" role="group" aria-label="Views"><button type="button" data-v="graph">Graph</button>' +
    '<button type="button" data-v="chart">Chart</button><button type="button" data-v="text">Text</button></div>' + LF +
    '<label><input id="own" type="checkbox"> Only units of the project (text)</label>' + LF +
    '<input id="find" type="search" aria-label="Filter the text by unit, class or call" placeholder="Unit, class or call">' + LF +
    '<label class="muted">Open source in <select id="editor"><option value="ide">RAD Studio</option><option value="vscode">VS Code</option></select></label></div></header>' + LF);
end;

procedure TRunOrderPage.AddMarks(pWarnings: Boolean; const pId, pTitle: string);
var
  Any: Boolean;
begin
  Any:= False;
  for var I: Integer:= 0 to High(FSteps) do
    for var Mark: TRunMark in FSteps[I].Marks do
    begin
      if Mark.IsWarning <> pWarnings then Continue;
      if not Any then FText.AppendFormat('<section id="%s"><h2>%s</h2><ul>' + LF, [pId, pTitle]);
      Any:= True;
      FText.AppendFormat('<li><span class="%s">%s</span> step %d, %s: %s%s</li>' + LF, [if pWarnings then 'mark' else 'note', MARK_KINDS[Mark.Kind], I + 1,
        HtmlEscape(StepText(FSteps[I])), HtmlEscape(Mark.Text), PlaceLink(Mark.FileName, Mark.Line)]);
    end;
  if Any then FText.Append('</ul></section>' + LF);
end;

{ The class of the frame around a step: a warning wins over a note. }
class function TRunOrderPage.FrameOf(const pStep: TRunStep): string;
begin
  Result:= '';
  for var Mark: TRunMark in pStep.Marks do
  begin
    if Mark.IsWarning then Exit(' risk');
    Result:= ' hint';
  end;
end;
procedure TRunOrderPage.AddLegend;
var
  Counts: array [TRunStepKind] of Integer;
begin
  FillChar(Counts, SizeOf(Counts), 0);
  for var Step: TRunStep in FSteps do Inc(Counts[Step.Kind]);
  FText.Append('<div class="legend">');
  for var Kind: TRunStepKind:= Low(TRunStepKind) to High(TRunStepKind) do
    if Counts[Kind] > 0 then FText.AppendFormat('<span><i class="k%d"></i>%s (%d)</span>', [Ord(Kind), KIND_TEXTS[Kind], Counts[Kind]]);
  FText.Append('</div>' + LF);
end;

{ One cell per step, row by row in the order of the run. }
procedure TRunOrderPage.AddChart;
begin
  FText.Append('<section id="chart"><h2>Every step, in the order of the run</h2>' + LF);
  AddLegend;
  FText.Append('<p class="muted">Left to right, then the next row. A red frame carries a warning, a dashed frame a note. A click opens the source.</p>' + LF);
  FText.AppendFormat('<svg width="%d" height="%d" role="img" aria-label="Steps in the order of the run">' + LF,
    [CELLS_PER_ROW * CELL + 2, ((Length(FSteps) + CELLS_PER_ROW - 1) div CELLS_PER_ROW) * (CELL + CELL_GAP) + 2]);
  for var I: Integer:= 0 to High(FSteps) do
  begin
    var Rect: string:= Format('<rect class="k%d%s" x="%d" y="%d" width="%d" height="%d"><title>%d  %s</title></rect>', [Ord(FSteps[I].Kind),
      FrameOf(FSteps[I]), (I mod CELLS_PER_ROW) * CELL + 1, (I div CELLS_PER_ROW) * (CELL + CELL_GAP) + 1, CELL - 2, CELL, I + 1, HtmlEscape(StepText(FSteps[I]))]);
    if FSteps[I].FileName = '' then
      FText.Append(Rect).Append(LF)
    else
      FText.Append('<a class="src" href="').Append(RowHref(FSteps[I].FileName, if FSteps[I].Line > 0 then FSteps[I].Line else 1)).Append('">').Append(Rect).Append('</a>' + LF);
  end;
  FText.Append('</svg></section>' + LF);
end;

procedure TRunOrderPage.Box(const pFile: string; pLine, pLeft, pTop, pWidth, pChars: Integer; const pClass, pText, pTip: string);
begin
  if pFile <> '' then FText.Append('<a class="src" href="').Append(RowHref(pFile, if pLine > 0 then pLine else 1)).Append('">');
  FText.AppendFormat('<rect class="%s" x="%d" y="%d" width="%d" height="%d" rx="4"><title>%s</title></rect><text x="%d" y="%d">%s</text>',
    [pClass, pLeft, pTop, pWidth, BOX_HEIGHT, HtmlEscape(pTip), pLeft + TEXT_LEFT, pTop + TEXT_BASE, HtmlEscape(Cut(pText, pChars))]);
  if pFile <> '' then FText.Append('</a>');
  FText.Append(LF);
end;

{ The steps from top to bottom, what each one calls to the right, and what that does to the right of it. Units that are not the
  project's own are folded into one box per run of them, unless they carry a mark. }
procedure TRunOrderPage.AddGraph;
var
  Top, Row, Folded, LastBottom: Integer;
  Svg: TStringBuilder;

  procedure Arrow;
  begin
    if LastBottom > 0 then FText.AppendFormat('<path d="M%d %dV%d" marker-end="url(#tip)"/>' + LF, [STEP_LEFT + ARROW_LEFT, LastBottom, Top - 1]);
    LastBottom:= Top + BOX_HEIGHT;
  end;

  procedure Link(pFromX, pFromTop, pToX, pToTop: Integer);
  begin
    FText.AppendFormat('<path d="M%d %dC%d %d %d %d %d %d"/>' + LF, [pFromX, pFromTop + BOX_HEIGHT div 2, pFromX + BEND, pFromTop + BOX_HEIGHT div 2,
      pToX - BEND, pToTop + BOX_HEIGHT div 2, pToX, pToTop + BOX_HEIGHT div 2]);
  end;

  procedure Unfold;
  begin
    if Folded = 0 then Exit;
    Arrow;
    Box('', 0, STEP_LEFT, Top, STEP_WIDTH, STEP_CHARS, 'act', Format('%d step%s in units of Delphi and libraries', [Folded, if Folded = 1 then '' else 's']), 'They are listed in the text view');
    Inc(Top, ROW_HEIGHT);
    Folded:= 0;
  end;

  procedure AddActions(const pStep: TRunStep; pStepTop: Integer);
  begin
    for var A: Integer:= 0 to High(pStep.Actions) do
    begin
      var RowTop: Integer:= pStepTop + Row * ROW_HEIGHT;
      Link(STEP_LEFT + STEP_WIDTH, pStepTop, ACTION_LEFT, RowTop);
      if A = MAX_ACTIONS then
      begin
        Box('', 0, ACTION_LEFT, RowTop, ACTION_WIDTH, CHARS_PER_BOX, 'act', Format('%d more', [Length(pStep.Actions) - A]), 'They are listed in the text view');
        Inc(Row);
        Exit;
      end;
      var Action: TRunAction:= pStep.Actions[A];
      Box(Action.FileName, Action.Action.Line, ACTION_LEFT, RowTop, ACTION_WIDTH, CHARS_PER_BOX, 'act', ActionText(Action.Action), Format('%s(%d)', [Action.FileName, Action.Action.Line]));
      for var N: Integer:= 0 to High(Action.Inner) do
      begin
        if N = MAX_INNER then Break;
        var InnerTop: Integer:= RowTop + N * ROW_HEIGHT;
        Link(ACTION_LEFT + ACTION_WIDTH, RowTop, INNER_LEFT, InnerTop);
        Box(Action.CalledFile, Action.Inner[N].Action.Line, INNER_LEFT, InnerTop, INNER_WIDTH, CHARS_PER_BOX, 'act', ActionText(Action.Inner[N].Action),
          Format('%s(%d)', [Action.CalledFile, Action.Inner[N].Action.Line]));
        if N > 0 then Inc(Row);
      end;
      Inc(Row);
    end;
  end;

begin
  { the height is known at the end: the drawing goes into a text of its own first }
  Svg:= FText;
  FText:= TStringBuilder.Create;
  try
    Top:= MARGIN;
    Folded:= 0;
    LastBottom:= 0;
    for var I: Integer:= 0 to High(FSteps) do
    begin
      var Step: TRunStep:= FSteps[I];
      if not IsShown(Step, True) then
      begin
        Inc(Folded);
        Continue;
      end;
      Unfold;
      Arrow;
      Box(Step.FileName, Step.Line, STEP_LEFT, Top, STEP_WIDTH, STEP_CHARS, Format('k%d%s', [Ord(Step.Kind), FrameOf(Step)]),
        Format('%d%s  %s', [I + 1, if Step.Certain then '' else '?', StepText(Step)]), StepText(Step) + (if Step.Note = '' then '' else ' - ' + Step.Note));
      Row:= 0;
      if Step.IsOwn then AddActions(Step, Top);
      Inc(Top, ROW_HEIGHT * (if Row > 1 then Row else 1));
    end;
    Unfold;
    Svg.Append('<section id="graph"><h2>What runs, what it calls, and what that does</h2>' + LF +
      '<p class="muted">Top to bottom is the order of the run. A click opens the source.</p>' + LF);
    Svg.AppendFormat('<svg width="%d" height="%d" role="img" aria-label="Steps with their calls">' + LF, [GRAPH_WIDTH, Top + MARGIN]);
    Svg.Append('<defs><marker id="tip" viewBox="0 0 8 8" refX="7" refY="4" markerWidth="7" markerHeight="7" orient="auto"><path d="M0 0L8 4L0 8"/></marker></defs>' + LF);
    Svg.Append(FText).Append('</svg></section>' + LF);
  finally
    FText.Free;
    FText:= Svg;
  end;
end;

{ A list of what a stretch does; what a called routine does is a list below its call. }
procedure TRunOrderPage.AddActions(const pActions: TArray<TRunAction>; pLeftOut: Integer);
begin
  for var Action: TRunAction in pActions do
  begin
    FText.Append('<li>').Append(Linked(if Action.CalledFile = '' then Action.FileName else Action.CalledFile,
      if Action.CalledFile = '' then Action.Action.Line else Action.CalledLine, ActionText(Action.Action))).Append(PlaceLink(Action.FileName, Action.Action.Line));
    if StopText(Action) <> '' then FText.Append(' <span class="muted">').Append(HtmlEscape(StopText(Action))).Append('</span>');
    if Action.Inner <> nil then
    begin
      FText.Append('<ul>');
      AddActions(Action.Inner, Action.LeftOut);
      FText.Append('</ul>');
    end;
    FText.Append('</li>');
  end;
  if pLeftOut > 0 then FText.AppendFormat('<li class="muted">and %d more</li>', [pLeftOut]);
end;

procedure TRunOrderPage.AddSteps;
begin
  FText.Append('<section id="text"><h2>Every step</h2><ol class="steps">' + LF);
  for var I: Integer:= 0 to High(FSteps) do
  begin
    var Step: TRunStep:= FSteps[I];
    var Key: string:= StepText(Step);
    for var Action: TRunAction in Step.Actions do Key:= Key + ' ' + Action.Action.Target;  // dl:ok concat-in-loop@0b5f -- REVIEWED 2026-12-30 STARTEND314: the few calls of one step
    FText.AppendFormat('<li class="k%d" data-o="%d" data-k="%s"><span class="n">%d%s</span>', [Ord(Step.Kind), Ord(IsShown(Step, True)), HtmlEscape(LowerCase(Key)), I + 1,
      if Step.Certain then '' else '?']);
    FText.Append(Linked(Step.FileName, Step.Line, StepText(Step))).Append(PlaceLink(Step.FileName, Step.Line));
    if Step.Note <> '' then FText.Append(' <span class="muted">').Append(HtmlEscape(Step.Note)).Append('</span>');
    if (Step.Marks <> nil) or (Step.Actions <> nil) then FText.Append('<ul>');
    for var Mark: TRunMark in Step.Marks do
      FText.AppendFormat('<li class="%s">%s: %s%s</li>', [if Mark.IsWarning then 'mark' else 'note', MARK_KINDS[Mark.Kind], HtmlEscape(Mark.Text), PlaceLink(Mark.FileName, Mark.Line)]);
    AddActions(Step.Actions, 0);
    if (Step.Marks <> nil) or (Step.Actions <> nil) then FText.Append('</ul>');
    FText.Append('</li>' + LF);
  end;
  FText.Append('</ol></section>' + LF);
end;

procedure TRunOrderPage.AddLimits;
begin
  FText.Append('<section id="limits"><h2>What this page does not know</h2><ul>' + LF);
  for var Limit: string in NotFollowedTexts(FReport, FSide) + FReport.Limits do FText.Append('<li>').Append(HtmlEscape(Limit)).Append('</li>' + LF);
  FText.Append('<li>A step with "?" may be missing in the run or stand at another place.</li></ul></section>' + LF);
end;

function TRunOrderPage.Build(const pOtherPage: string): string;
begin
  AddHead(pOtherPage);
  AddMarks(True, 'warnings', 'Warnings: the source shows a use after the end');
  AddMarks(False, 'notes', 'Notes: still there at the end, no harm is shown');
  AddGraph;
  AddChart;
  AddSteps;
  AddLimits;
  FText.Append('<script>' + LF + PAGE_SCRIPT + LF + '</script></body></html>' + LF);
  Result:= FText.ToString;
end;

function RunOrderHtml(const pReport: TRunOrderReport; pSide: TRunOrderSide; const pOtherPage: string): string;
begin
  var Page: TRunOrderPage:= TRunOrderPage.Create(pReport, pSide);
  try
    Result:= Page.Build(pOtherPage);
  finally
    Page.Free;
  end;
end;

end.
