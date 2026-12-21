unit DRagLint.Site.Team;

{ The static pages of `team-site`: what a folder of result bundles (DRagLint.Report.TeamBundle) says about each project.

  Layout of the output folder:
    index.html                   every project: the latest revision, its findings, the change and a small trend
    projects\<project>.html      one page per project and branch: figures, trend by severity, new and fixed findings,
                                 top rules and units, coverage and size, and every revision as a table
    team.css                     the style sheet (light and dark)
    .drag-lint-team-site         the marker that lets a later run replace this folder's generated files

  COMPARABLE RUNS ONLY. Two revisions are compared when the engine version, the rule set, the configuration and the
  presence of a library index are the same. Otherwise the trend breaks between them, the reason is named, and no finding
  counts as new or fixed: a new rule must not look like worse code.

  Same bundles, same bytes: revisions are ordered by commit time, then revision id; no page holds the time it was made.
  All text of a bundle is escaped (HtmlEscape): a message can quote any string of the source. }

interface

uses
  System.SysUtils; // dl:unit System.SysUtils accepted -- PathDelim is the path-separator const that travels with the file-name routines this unit calls

const
  /// <summary>The marker file a generated folder holds.</summary>
  TEAM_SITE_MARKER = '.drag-lint-team-site';

type
  /// <summary>The pages could not be made.</summary>
  ETeamSite = class(Exception);

  /// <summary>The output folder holds files and no TEAM_SITE_MARKER, or is the store itself: nothing was touched.</summary>
  ETeamSiteOutDir = class(ETeamSite);

  /// <summary>What GenerateTeamSite did.</summary>
  TTeamSiteResult = record
    /// <summary>Project pages of this run.</summary>
    Projects: Integer;
    /// <summary>Bundles read.</summary>
    Bundles: Integer;
    /// <summary>Files written because their content changed.</summary>
    Written: Integer;
    /// <summary>Pages of an earlier run removed, because their project has no bundle any more.</summary>
    Removed: Integer;
    /// <summary>One line per bundle that could not be read: file name and reason.</summary>
    Unreadable: TArray<string>;
  end;

/// <summary>Writes the pages of every bundle below a store folder.</summary>
/// <param name="pStore">The store team-export writes; searched with its subfolders.</param>
/// <param name="pOutDir">The folder of the pages: new, empty, or made by an earlier run.</param>
/// <returns>The counts.</returns>
/// <exception cref="ETeamSiteOutDir">pOutDir holds files of something else (nothing is touched).</exception>
/// <exception cref="ETeamSite">The store does not exist or holds no readable bundle (nothing is touched).</exception>
/// <remarks>
/// A bundle that cannot be read is left out and named on the page and in the result. Read-only for the store.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.TeamSite.Execute (DRagLint.CLI.TeamSite.pas)</para>
/// <para>Calls: DRagLint.Site.Team.TTeamSiteRun.Create, DRagLint.Site.Team.TTeamSiteRun.Execute</para>
/// <para>Returns: Run.Execute</para>
/// <seealso cref="DRagLint.Site.Team.TTeamSiteRun.Create"/>
/// <seealso cref="DRagLint.Site.Team.TTeamSiteRun.Execute"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function GenerateTeamSite(const pStore, pOutDir: string): TTeamSiteResult;

implementation

uses
  System.Classes, System.IOUtils, System.StrUtils, System.Math, System.Generics.Collections, System.Generics.Defaults,
  DRagLint.Report.TeamBundle, DRagLint.Site.Html;  // dl:ok uses-global-census@d684 -- REVIEWED 2026-12-20 the extension belongs to the bundle format

const
  LF = #10;
  CSS_FILE = 'team.css';
  PROJECTS_DIR = 'projects';
  HTML_EXT = '.html';
  SHORT_ID = 10;
  MIN_HEX_ID = 12;
  LISTED_FINDINGS = 50;
  TOP_ROWS = 12;
  PERCENT = 100;
  METRIC_CODE_LINES = 'body_loc';
  DASH = '&ndash;';
  { chart geometry, in SVG user units }
  CHART_W = 270;
  CHART_H = 168;
  PLOT_LEFT = 40;
  PLOT_RIGHT = 218;
  PLOT_TOP = 22;
  PLOT_BOTTOM = 140;
  DATE_Y = 160;
  LABEL_GAP = 8;
  TEXT_DROP = 4;
  BREAK_LABEL_Y = 14;
  DOT_R = 4;
  MAX_DOTS = 10;
  { the small trend of the project list }
  SPARK_W = 120;
  SPARK_H = 28;
  SPARK_PAD = 5;

type
  TTeamSeverity = (tsError, tsWarning, tsInfo, tsHint);
  TSeverityCounts = array[TTeamSeverity] of Integer;

const
  SEVERITY_ID: array[TTeamSeverity] of string = ('error', 'warning', 'info', 'hint');
  SEVERITY_TITLE: array[TTeamSeverity] of string = ('Errors', 'Warnings', 'Info', 'Hints');

  CSS = ':root{color-scheme:light dark;--page:#f9f9f9;--card:#fff;--ink:#191919;--ink2:#666;--grid:#e7e7e7;--axis:#c2c2c2;' +
    '--line:#257de0;--wash:rgba(37,125,224,.10);--hover:rgba(11,11,11,.06);--edge:rgba(11,11,11,.10);--link:#1b64be;' +
    '--good:#006c10;--bad:#b3261e;--error:#dc3c3d;--warning:#fbb315;--info:#257de0;--hint:#8a8a8a}' + LF +
    '@media (prefers-color-scheme:dark){:root{--page:#0b0b0b;--card:#191919;--ink:#efefef;--ink2:#9c9c9c;--grid:#303030;' +
    '--axis:#474747;--line:#338ced;--wash:rgba(51,140,237,.16);--hover:rgba(255,255,255,.08);--edge:rgba(255,255,255,.10);' +
    '--link:#6aabf1;--good:#53c556;--bad:#f08a84;--info:#338ced}}' + LF +
    '*{box-sizing:border-box}' + LF +
    'body{margin:0;background:var(--page);color:var(--ink);font:15px/1.5 system-ui,-apple-system,"Segoe UI",sans-serif}' + LF +
    'main{max-width:1240px;margin:0 auto;padding:24px 20px 48px}' + LF +
    'h1{font-size:26px;line-height:1.25;margin:4px 0 6px;overflow-wrap:anywhere}' + LF +
    'h2{font-size:18px;margin:32px 0 10px}h3{font-size:14px;margin:0 0 4px;font-weight:600}' + LF +
    'a{color:var(--link)}p{margin:6px 0}code{font:13px/1.4 Consolas,ui-monospace,monospace;overflow-wrap:anywhere}' + LF +
    '.list{margin-top:18px}.list td,.list th{vertical-align:middle}.list svg{display:block}' + LF +
    '.sub{color:var(--ink2)}.good{color:var(--good)}.bad{color:var(--bad)}' + LF +
    '.card{background:var(--card);border:1px solid var(--edge);border-radius:8px;padding:14px 16px}' + LF +
    '.tiles{display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:12px;margin-top:18px}' + LF +
    '.tile b{display:block;font-size:28px;line-height:1.2;font-weight:600}.tile>span{color:var(--ink2);font-size:13px}' + LF +
    '.tile small{display:block;font-size:13px;min-height:20px}' + LF +
    '.charts{display:grid;grid-template-columns:1fr;gap:12px}@media(min-width:620px){.charts{grid-template-columns:1fr 1fr}}@media(min-width:1100px){.charts{grid-template-columns:repeat(4,1fr)}}' + LF +
    '.charts svg{display:block;width:100%;max-width:400px;height:auto}' + LF +
    '.pair{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,420px),1fr));gap:12px}.pair>*{min-width:0}' + LF +
    'svg text{fill:var(--ink2);font:11px system-ui,-apple-system,"Segoe UI",sans-serif}svg .end{fill:var(--ink);font-size:12px;font-weight:600}' + LF +
    '.g{stroke:var(--grid)}.ax{stroke:var(--axis)}.ln{fill:none;stroke:var(--line);stroke-width:2;stroke-linejoin:round;stroke-linecap:round}' + LF +
    '.dot{fill:var(--line);stroke:var(--card);stroke-width:2}.brk{stroke:var(--ink2);stroke-width:1.5;stroke-dasharray:6 4}' + LF +
    '.hit{fill:transparent}.hit:hover{fill:var(--hover)}' + LF +
    '.scroll{overflow-x:auto;background:var(--card);border:1px solid var(--edge);border-radius:8px}' + LF +
    'table{border-collapse:collapse;width:100%;font-size:14px}th,td{text-align:left;padding:7px 12px;vertical-align:top;border-top:1px solid var(--grid)}' + LF +
    'thead th{border-top:0;color:var(--ink2);font-weight:600;font-size:13px;white-space:nowrap}' + LF +
    '.n{text-align:right;font-variant-numeric:tabular-nums;white-space:nowrap}.nw{white-space:nowrap}.msg{overflow-wrap:anywhere;min-width:220px}' + LF +
    '.path{overflow-wrap:anywhere;min-width:160px}' + LF +
    '.bar{display:block;height:10px;min-width:2px;border-radius:0 4px 4px 0;background:var(--line)}.barcell{width:35%;min-width:80px;vertical-align:middle}' + LF +
    '.sev{white-space:nowrap}.sev:before{content:"";display:inline-block;width:9px;height:9px;border-radius:50%;margin-right:6px;background:var(--hint)}' + LF +
    '.sev.error:before{background:var(--error);border-radius:1px}.sev.warning:before{background:var(--warning);border-radius:0;clip-path:polygon(50% 0,100% 100%,0 100%)}.sev.info:before{background:var(--info)}' + LF +
    '.notes{margin:10px 0 0;padding-left:20px}footer{margin-top:36px;color:var(--ink2);font-size:13px}' + LF;

type
  { one revision of one project, without the findings themselves }
  TTeamPoint = class
  public
    Bundle: TTeamBundle;         { Findings and MetricsLine are emptied once counted }
    Counts: TSeverityCounts;     { open findings }
    Accepted: Integer;
    CodeLines: Integer;
    BreakReason: string;         { why it cannot be compared with the one before; '' = it can, or it is the first }
    Compared: Boolean;
    Added: TArray<TTeamFinding>;
    Fixed: TArray<TTeamFinding>;
    NewlyAccepted: Integer;
    function Open: Integer;
  end;

  { one page: a project, and a branch when the bundles name one; the points are in time order }
  TTeamProject = class
  public
    Name, Branch, Url: string;
    Points: TObjectList<TTeamPoint>;
    Rules, Units: TArray<TPair<string, Integer>>; { of the latest revision, most findings first }
    constructor Create(const pHeader: TTeamBundle);
    destructor Destroy; override;
    function Title: string;
    function Latest: TTeamPoint;
  end;

  { where a bundle is, and its header }
  TTeamSource = record
    Path: string;
    Header: TTeamBundle;
  end;

  TPointValue = reference to function(pPoint: TTeamPoint): Double;
  TValueText = reference to function(pValue: Double): string;

  TTeamSiteRun = class  // dl:ok high-response@1ced -- REVIEWED 2026-12-20 one run from store to pages; its response set is file and collection calls of five short methods
  private
    FStore, FOutDir: string;
    FProjects: TObjectList<TTeamProject>;
    FOwnFiles: TDictionary<string, Boolean>;
    FResult: TTeamSiteResult;
    procedure PrepareOutDir;
    function FindSources: TArray<TTeamSource>;
    procedure Load;
    procedure Emit(const pRelative, pText: string);
    procedure RemoveStalePages;
  public
    constructor Create(const pStore, pOutDir: string);
    destructor Destroy; override;
    function Execute: TTeamSiteResult;
  end;

{ ---- model ---- }

function TTeamPoint.Open: Integer;
begin
  Result:= SumInt(Counts);
end;

constructor TTeamProject.Create(const pHeader: TTeamBundle);
begin
  inherited Create;
  Name:= pHeader.Project;
  Branch:= pHeader.Branch;
  Url:= PROJECTS_DIR + '/' + TeamFileName(Name) + (if Branch <> '' then '~' + TeamFileName(Branch) else '') + HTML_EXT;
  Points:= TObjectList<TTeamPoint>.Create(True);
end;

destructor TTeamProject.Destroy;
begin
  Points.Free;
  inherited Destroy;
end;

function TTeamProject.Title: string;
begin
  Result:= Name + (if Branch <> '' then ' (' + Branch + ')' else '');
end;

function TTeamProject.Latest: TTeamPoint;
begin
  Result:= Points.Last;
end;

{ An unknown severity counts as info, as lint-all's own summary line does. }
function SeverityOf(const pFinding: TTeamFinding): TTeamSeverity;
begin
  for Result:= Low(TTeamSeverity) to High(TTeamSeverity) do
    if SameText(pFinding.Severity, SEVERITY_ID[Result]) then
      Exit;
  Result:= tsInfo;
end;

{ Why two revisions cannot be compared; '' when they can. }
function BreakBetween(const pFrom, pTo: TTeamBundle): string;
begin
  var Reasons: TArray<string>:= nil;
  if pFrom.EngineVersion <> pTo.EngineVersion then
    Reasons:= Reasons + [Format('engine version %s to %s', [pFrom.EngineVersion, pTo.EngineVersion])];
  if pFrom.RuleSet <> pTo.RuleSet then
    Reasons:= Reasons + [if pFrom.RuleCount = pTo.RuleCount then 'another set of rules' else
      Format('another set of rules (%d to %d)', [pFrom.RuleCount, pTo.RuleCount])];
  if pFrom.ConfigDigest <> pTo.ConfigDigest then
    Reasons:= Reasons + ['another lint configuration'];
  if pFrom.HasLibrary <> pTo.HasLibrary then
    Reasons:= Reasons + [if pTo.HasLibrary then 'now with a library index' else 'now without a library index'];
  Result:= string.Join(', ', Reasons);
end;

function PrintsOf(const pFindings: TArray<TTeamFinding>): TDictionary<string, Boolean>;
begin
  Result:= TDictionary<string, Boolean>.Create;
  for var Finding in pFindings do
    Result.AddOrSetValue(Finding.Fingerprint, Finding.Accepted);
end;

{ fills Added / Fixed / NewlyAccepted from the findings of two comparable revisions }
procedure Compare(pPoint: TTeamPoint; const pBefore, pNow: TArray<TTeamFinding>);
begin
  var Before:= PrintsOf(pBefore);
  var Now:= PrintsOf(pNow);
  var Added:= TList<TTeamFinding>.Create;
  var Fixed:= TList<TTeamFinding>.Create;
  try
    var Accepted: Boolean;
    for var Finding in pNow do
      if not Finding.Accepted and (not Before.TryGetValue(Finding.Fingerprint, Accepted) or Accepted) then
        Added.Add(Finding);
    for var Finding in pBefore do
      if not Finding.Accepted then
        if not Now.TryGetValue(Finding.Fingerprint, Accepted) then
          Fixed.Add(Finding)
        else if Accepted then
          Inc(pPoint.NewlyAccepted);
    pPoint.Added:= Added.ToArray;
    pPoint.Fixed:= Fixed.ToArray;
    pPoint.Compared:= True;
  finally
    Fixed.Free;
    Added.Free;
    Now.Free;
    Before.Free;
  end;
end;

{ the open findings by rule (pByRule) or by file, most first, then by name }
function TopOf(const pFindings: TArray<TTeamFinding>; pByRule: Boolean): TArray<TPair<string, Integer>>;
begin
  var Counts:= TDictionary<string, Integer>.Create;
  try
    for var Finding in pFindings do
      if not Finding.Accepted then
      begin
        var Key:= if pByRule then Finding.Rule else Finding.Path;
        var Count: Integer;
        if not Counts.TryGetValue(Key, Count) then
          Count:= 0;
        Counts.AddOrSetValue(Key, Count + 1);
      end;
    Result:= Counts.ToArray;
  finally
    Counts.Free;
  end;
  TArray.Sort<TPair<string, Integer>>(Result, TComparer<TPair<string, Integer>>.Construct(
    function(const pLeft, pRight: TPair<string, Integer>): Integer
    begin
      Result:= pRight.Value - pLeft.Value;
      if Result = 0 then
        Result:= CompareStr(pLeft.Key, pRight.Key);
    end));
end;

{ ---- text ---- }

function ShortId(const pRevision: string): string;
begin
  Result:= pRevision;
  if Length(pRevision) < MIN_HEX_ID then
    Exit;
  for var Ch in pRevision do
    if not CharInSet(Ch, ['0'..'9', 'a'..'f']) then
      Exit;
  Result:= pRevision.Substring(0, SHORT_ID);
end;

function RevisionHtml(pPoint: TTeamPoint): string;
begin
  Result:= '<code title="' + HtmlEscape(pPoint.Bundle.Revision) + '">' + HtmlEscape(ShortId(pPoint.Bundle.Revision)) + '</code>' +
    (if pPoint.Bundle.LocalChanges then ' <span class="sub">+ local changes</span>' else '');
end;

{ 2026-12-20T09:14:00Z -> 2026-12-20 09:14, or the day alone }
function TimeText(const pIso: string; pDayOnly: Boolean): string;
const
  DAY_CHARS = 10;
  MINUTE_CHARS = 16;
begin
  Result:= pIso.Substring(0, if pDayOnly then DAY_CHARS else MINUTE_CHARS).Replace('T', ' ');
end;

function Number(pValue: Integer): string;
begin
  Result:= FormatFloat('#,##0', pValue, TFormatSettings.Invariant);
end;

{ as Number, but 12.9K from ten thousand on: what fits beside a small chart }
function ShortNumber(pValue: Double): string;
const
  THOUSAND = 1_000;
  MILLION = 1_000_000;
  COMPACT_FROM = 10_000;
begin
  if pValue >= MILLION then
    Result:= FormatFloat('0.#', pValue / MILLION, TFormatSettings.Invariant) + 'M'
  else if pValue >= COMPACT_FROM then
    Result:= FormatFloat('0.#', pValue / THOUSAND, TFormatSettings.Invariant) + 'K'
  else
    Result:= Number(Round(pValue));
end;

function PercentText(pValue: Double): string;
begin
  Result:= FormatFloat('0.0', pValue, TFormatSettings.Invariant) + '%';
end;

function CoverageOf(const pCoverage: TTeamCoverage): Double;
begin
  Result:= if pCoverage.HasData then PERCENT * pCoverage.LinesCovered / pCoverage.LinesTotal else 0;
end;

function Plural(pCount: Integer; const pOne: string): string;
begin
  Result:= Number(pCount) + ' ' + pOne + (if pCount = 1 then '' else 's');
end;

function PageHead(const pTitle, pPrefix: string): string;
begin
  Result:= '<!doctype html>' + LF + '<html lang="en">' + LF + '<meta charset="utf-8">' + LF +
    '<meta http-equiv="Content-Security-Policy" content="default-src ''none''; style-src ''self'' ''unsafe-inline''; ' +
    'base-uri ''none''; form-action ''none''">' + LF +
    '<meta name="viewport" content="width=device-width, initial-scale=1">' + LF +
    '<title>' + HtmlEscape(pTitle) + '</title>' + LF +
    '<link rel="stylesheet" href="' + pPrefix + CSS_FILE + '">' + LF + '<main>' + LF;
end;

function PageFoot(const pText: string): string;
begin
  Result:= '<footer>' + pText + '</footer>' + LF + '</main>' + LF + '</html>' + LF;
end;

{ ---- charts ---- }

function Coord(pValue: Double): string;
begin
  Result:= FormatFloat('0.#', pValue, TFormatSettings.Invariant);
end;

{ the step of an axis with two steps that reaches pMax: 1, 2 or 5 times a power of ten }
function AxisStep(pMax: Double): Double;
const
  STEPS: array[0..3] of Integer = (1, 2, 5, 10);
  AXIS_STEPS = 2;
begin
  var Power: Double:= 1;
  while Power * STEPS[High(STEPS)] * AXIS_STEPS < pMax do
    Power:= Power * STEPS[High(STEPS)];
  Result:= Power;
  for var Step in STEPS do
    if Power * Step * AXIS_STEPS >= pMax then
      Exit(Power * Step);
end;

function XOf(pIndex, pCount: Integer; pLeft, pRight: Double): Double;
begin
  Result:= if pCount < 2 then (pLeft + pRight) / 2 else pLeft + pIndex * (pRight - pLeft) / (pCount - 1);
end;

{ The line through pYs, cut at every break. A piece of one point draws nothing here: its dot shows it. }
function Pieces(const pPoints: TObjectList<TTeamPoint>; const pXs, pYs: TArray<Double>): string;
begin
  Result:= '';
  var Piece:= '';
  var Count:= 0;
  for var I:= 0 to High(pXs) do
  begin
    if pPoints[I].BreakReason <> '' then
    begin
      if Count > 1 then
        Result:= Result + '<polyline class="ln" points="' + Piece.TrimRight + '"/>';
      Piece:= '';
      Count:= 0;
    end;
    Piece:= Piece + Coord(pXs[I]) + ',' + Coord(pYs[I]) + ' ';
    Inc(Count);
  end;
  if Count > 1 then
    Result:= Result + '<polyline class="ln" points="' + Piece.TrimRight + '"/>';
end;

{ True for a point that no line touches }
function IsAlone(const pPoints: TObjectList<TTeamPoint>; pIndex: Integer): Boolean;
begin
  var Joined:= ((pIndex > 0) and (pPoints[pIndex].BreakReason = '')) or
    ((pIndex < pPoints.Count - 1) and (pPoints[pIndex + 1].BreakReason = ''));
  Result:= not Joined;
end;

function TextAt(pX, pY: Double; const pAnchor, pClass, pText: string): string;
begin
  Result:= '<text x="' + Coord(pX) + '" y="' + Coord(pY) + '" text-anchor="' + pAnchor + '"' +
    (if pClass <> '' then ' class="' + pClass + '"' else '') + '>' + pText + '</text>';
end;

function LineAt(const pClass: string; pX1, pY1, pX2, pY2: Double): string;
begin
  Result:= '<line class="' + pClass + '" x1="' + Coord(pX1) + '" y1="' + Coord(pY1) + '" x2="' + Coord(pX2) + '" y2="' +
    Coord(pY2) + '"/>';
end;

{ the axis: three grid lines with their values }
function AxisHtml(pStep: Double; const pText: TValueText): string;
const
  AXIS_STEPS = 2;
begin
  Result:= '';
  for var Tick:= 0 to AXIS_STEPS do
  begin
    var Y:= PLOT_BOTTOM - Tick * (PLOT_BOTTOM - PLOT_TOP) / AXIS_STEPS;
    Result:= Result + LineAt(if Tick = 0 then 'ax' else 'g', PLOT_LEFT, Y, PLOT_RIGHT, Y) +
      TextAt(PLOT_LEFT - LABEL_GAP, Y + TEXT_DROP, 'end', '', pText(Tick * pStep));
  end;
end;

{ the dashed lines of the breaks, numbered as BreakNotes lists them }
function BreaksHtml(const pPoints: TObjectList<TTeamPoint>; const pXs: TArray<Double>): string;
begin
  Result:= '';
  var No:= 0;
  for var I:= 1 to High(pXs) do
    if pPoints[I].BreakReason <> '' then
    begin
      Inc(No);
      var X:= (pXs[I - 1] + pXs[I]) / 2;
      Result:= Result + LineAt('brk', X, PLOT_TOP, X, PLOT_BOTTOM) + TextAt(X, BREAK_LABEL_Y, 'middle', '', No.ToString);
    end;
end;

{ One panel: a single series over the revisions, equally spaced. Hovering a revision shows its value (SVG title). }
function ChartHtml(const pPoints: TObjectList<TTeamPoint>; const pTitleHtml, pName: string; const pValue: TPointValue;
  const pText: TValueText; pFixedMax: Double = 0): string;
begin
  var Count:= pPoints.Count;
  var Xs, Ys: TArray<Double>;
  SetLength(Xs, Count);
  SetLength(Ys, Count);
  var Top: Double:= pFixedMax;
  if Top = 0 then
    for var Point in pPoints do
      Top:= Max(Top, pValue(Point));
  var Step:= AxisStep(Top);
  for var I:= 0 to Count - 1 do
  begin
    Xs[I]:= XOf(I, Count, PLOT_LEFT + DOT_R, PLOT_RIGHT - DOT_R);  // dl:ok argument-narrows@38a6 -- REVIEWED 2026-12-21 v210 INTLINT: a list/collection Count of an in-memory structure, far below MaxInt; the narrowing cannot truncate here
    Ys[I]:= PLOT_BOTTOM - pValue(pPoints[I]) / (Step + Step) * (PLOT_BOTTOM - PLOT_TOP);
  end;
  var Last:= pText(pValue(pPoints.Last));
  var SB:= TStringBuilder.Create;
  try
    SB.Append('<div class="card"><h3>').Append(pTitleHtml).Append('</h3><svg viewBox="0 0 ').Append(CHART_W).Append(' ')
      .Append(CHART_H).Append('" role="img" aria-label="').Append(HtmlEscape(Format('%s over %d revisions, latest %s', [pName, Count, Last])))
      .Append('">').Append(AxisHtml(Step, pText)).Append(BreaksHtml(pPoints, Xs)).Append(Pieces(pPoints, Xs, Ys));
    for var I:= 0 to Count - 1 do
      if (Count <= MAX_DOTS) or (I = Count - 1) or IsAlone(pPoints, I) then
        SB.Append('<circle class="dot" cx="').Append(Coord(Xs[I])).Append('" cy="').Append(Coord(Ys[I])).Append('" r="')
          .Append(DOT_R).Append('"/>');
    SB.Append(TextAt(Xs[Count - 1] + LABEL_GAP, Ys[Count - 1] + TEXT_DROP, 'start', 'end', Last));
    if Count > 1 then
      SB.Append(TextAt(PLOT_LEFT, DATE_Y, 'start', '', TimeText(pPoints.First.Bundle.CommitTime, True)))
        .Append(TextAt(PLOT_RIGHT, DATE_Y, 'end', '', TimeText(pPoints.Last.Bundle.CommitTime, True)))
    else
      SB.Append(TextAt(Xs[0], DATE_Y, 'middle', '', TimeText(pPoints.Last.Bundle.CommitTime, True)));
    var Band:= if Count < 2 then PLOT_RIGHT - PLOT_LEFT else Xs[1] - Xs[0];
    for var I:= 0 to Count - 1 do
    begin
      var Left:= Max(Xs[I] - Band / 2, PLOT_LEFT);
      SB.Append('<rect class="hit" x="').Append(Coord(Left)).Append('" y="').Append(PLOT_TOP).Append('" width="')
        .Append(Coord(Min(Xs[I] + Band / 2, PLOT_RIGHT) - Left)).Append('" height="').Append(PLOT_BOTTOM - PLOT_TOP)
        .Append('"><title>').Append(HtmlEscape(TimeText(pPoints[I].Bundle.CommitTime, False) + '  ' +
          ShortId(pPoints[I].Bundle.Revision) + ': ' + pText(pValue(pPoints[I])))).Append('</title></rect>');
    end;
    Result:= SB.Append('</svg></div>').Append(LF).ToString;
  finally
    SB.Free;
  end;
end;

{ the open findings of every revision without axes, for the project list }
function SparkHtml(pProject: TTeamProject): string;
begin
  var Count:= pProject.Points.Count;
  var Top:= 1;
  for var Point in pProject.Points do
    Top:= Max(Top, Point.Open);
  var Xs, Ys: TArray<Double>;
  SetLength(Xs, Count);
  SetLength(Ys, Count);
  for var I:= 0 to Count - 1 do
  begin
    Xs[I]:= XOf(I, Count, SPARK_PAD, SPARK_W - SPARK_PAD);  // dl:ok argument-narrows@0df8 -- REVIEWED 2026-12-21 v210 INTLINT: a list/collection Count of an in-memory structure, far below MaxInt; the narrowing cannot truncate here
    Ys[I]:= SPARK_H - SPARK_PAD - pProject.Points[I].Open / Top * (SPARK_H - SPARK_PAD - SPARK_PAD);
  end;
  Result:= Format('<svg width="%d" height="%d" viewBox="0 0 %d %d" role="img" aria-label="Open findings over %s">',
    [SPARK_W, SPARK_H, SPARK_W, SPARK_H, Plural(Count, 'revision')]) + Pieces(pProject.Points, Xs, Ys);  // dl:ok argument-narrows@5236 -- REVIEWED 2026-12-21 v210 INTLINT: a list/collection Count of an in-memory structure, far below MaxInt; the narrowing cannot truncate here
  for var I:= 0 to Count - 1 do
    if (I = Count - 1) or IsAlone(pProject.Points, I) then
      Result:= Result + Format('<circle class="dot" cx="%s" cy="%s" r="%d"/>', [Coord(Xs[I]), Coord(Ys[I]), DOT_R]);  // dl:ok concat-in-loop@ec33 -- REVIEWED 2026-12-20 a few short rows: one per break, per project or at most TOP_ROWS
  Result:= Result + '</svg>';
end;

{ ---- the project page ---- }

function Tile(const pLabel, pValue, pNoteHtml: string): string;
begin
  Result:= '<div class="card tile"><span>' + pLabel + '</span><b>' + pValue + '</b><small>' + pNoteHtml + '</small></div>' + LF;
end;

{ '+3 since the previous', coloured by whether it is better }
function DeltaHtml(pDelta: Integer; pMoreIsWorse: Boolean): string;
begin
  if pDelta = 0 then
    Exit('<span class="sub">unchanged</span>');
  var Text:= (if pDelta > 0 then '+' else '&minus;') + Number(Abs(pDelta));
  Result:= if pMoreIsWorse then '<span class="' + (if pDelta > 0 then 'bad' else 'good') + '">' + Text + '</span>'
    else '<span class="sub">' + Text + '</span>';
  Result:= Result + ' <span class="sub">since the previous</span>';
end;

{ the revision before the latest; nil when there is none or it cannot be compared }
function ComparableBefore(pProject: TTeamProject): TTeamPoint;
begin
  Result:= if pProject.Latest.Compared then pProject.Points[pProject.Points.Count - 2] else nil;
end;

function TilesHtml(pProject: TTeamProject): string;
begin
  var Now:= pProject.Latest;
  var Before:= ComparableBefore(pProject);
  var HasBefore:= Before <> nil;
  Result:= '<div class="tiles">' + LF +
    Tile('Open findings', Number(Now.Open), if HasBefore then DeltaHtml(Now.Open - Before.Open, True) else '') +
    Tile('New', if HasBefore then Number(Length(Now.Added)) else DASH, '') +
    Tile('Fixed', if HasBefore then Number(Length(Now.Fixed)) else DASH, '') +
    Tile('Accepted', Number(Now.Accepted), if HasBefore then DeltaHtml(Now.Accepted - Before.Accepted, False) else '');
  if Now.Bundle.Coverage.HasData then
    Result:= Result + Tile('Line coverage', PercentText(CoverageOf(Now.Bundle.Coverage)),
      '<span class="sub">' + Number(Now.Bundle.Coverage.LinesCovered) + ' of ' + Number(Now.Bundle.Coverage.LinesTotal) + ' lines</span>');
  Result:= Result + Tile('Lines in routines', Number(Now.CodeLines),
    if pProject.Points.Count > 1 then DeltaHtml(Now.CodeLines - pProject.Points[pProject.Points.Count - 2].CodeLines, False) else '') +
    '</div>' + LF;
end;

{ the numbered reasons of the dashed lines }
function BreakNotes(pProject: TTeamProject): string;
begin
  Result:= '';
  for var Point in pProject.Points do
    if Point.BreakReason <> '' then
      Result:= Result + '<li>before ' + RevisionHtml(Point) + ' (' + TimeText(Point.Bundle.CommitTime, True) + '): ' +
        HtmlEscape(Point.BreakReason) + '</li>' + LF;
  if Result <> '' then
    Result:= '<p class="sub">A dashed line: the revisions on its two sides were checked differently, so their numbers cannot be ' +
      'compared.</p>' + LF + '<ol class="notes">' + LF + Result + '</ol>' + LF;
end;

function SeverityHtml(pSeverity: TTeamSeverity; const pText: string): string;
begin
  Result:= '<span class="sev ' + SEVERITY_ID[pSeverity] + '">' + pText + '</span>';
end;

{ returns the value reader of one severity: a routine of its own, so each closure keeps its own pSeverity }
function CountOf(pSeverity: TTeamSeverity): TPointValue;
begin
  Result:=
    function(pPoint: TTeamPoint): Double
    begin
      Result:= pPoint.Counts[pSeverity];
    end;
end;

{ Coverage over the revisions that have it. They are drawn as a list of their own: a revision without a report is no 0 %. }
function CoverageChart(pProject: TTeamProject): string;
begin
  var Covered:= TObjectList<TTeamPoint>.Create(True);
  try
    for var Point in pProject.Points do
      if Point.Bundle.Coverage.HasData then
      begin
        var Shown:= TTeamPoint.Create; { coverage does not depend on the rules: no break }
        Shown.Bundle:= Point.Bundle;
        Covered.Add(Shown);
      end;
    Result:= ChartHtml(Covered, 'Line coverage', 'Line coverage',
      function(pPoint: TTeamPoint): Double
      begin
        Result:= CoverageOf(pPoint.Bundle.Coverage);
      end,
      function(pValue: Double): string
      begin
        Result:= FormatFloat('0.#', pValue, TFormatSettings.Invariant) + '%';
      end, PERCENT);
  finally
    Covered.Free;
  end;
end;

function TrendHtml(pProject: TTeamProject): string;
begin
  var AsNumber: TValueText:= ShortNumber;
  Result:= '<h2>Open findings by severity</h2>' + LF + '<div class="charts">' + LF;
  for var Severity:= Low(TTeamSeverity) to High(TTeamSeverity) do
    Result:= Result + ChartHtml(pProject.Points, SeverityHtml(Severity, SEVERITY_TITLE[Severity]), SEVERITY_TITLE[Severity],  // dl:ok concat-in-loop@5818 -- REVIEWED 2026-12-20 a few short rows: one per break, per project or at most TOP_ROWS
      CountOf(Severity), AsNumber);
  Result:= Result + '</div>' + LF + BreakNotes(pProject) + '<h2>Size and coverage</h2>' + LF + '<div class="charts">' + LF +
    ChartHtml(pProject.Points, 'Lines in routines', 'Lines in routines',
      function(pPoint: TTeamPoint): Double
      begin
        Result:= pPoint.CodeLines;
      end, AsNumber);
  if pProject.Latest.Bundle.Coverage.HasData then
    Result:= Result + CoverageChart(pProject);
  Result:= Result + '</div>' + LF;
end;

function FindingsTable(const pFindings: TArray<TTeamFinding>): string;
begin
  var HasMessages:= False;
  for var Finding in pFindings do
    HasMessages:= HasMessages or (Finding.Message <> '');
  var SB:= TStringBuilder.Create;
  try
    SB.Append('<div class="scroll"><table><thead><tr><th>Severity</th><th>Rule</th><th>Place</th>')
      .Append(if HasMessages then '<th>Message</th>' else '').Append('</tr></thead><tbody>').Append(LF);
    for var I:= 0 to Min(High(pFindings), LISTED_FINDINGS - 1) do
    begin
      var Finding:= pFindings[I];
      SB.Append('<tr><td>').Append(SeverityHtml(SeverityOf(Finding), HtmlEscape(Finding.Severity))).Append('</td><td class="nw">')
        .Append(HtmlEscape(Finding.Rule)).Append('</td><td class="path"><code>').Append(HtmlEscape(Finding.Path)).Append(':')
        .Append(Finding.Line).Append('</code></td>');
      if HasMessages then
        SB.Append('<td class="msg">').Append(HtmlEscape(Finding.Message)).Append('</td>');
      SB.Append('</tr>').Append(LF);
    end;
    SB.Append('</tbody></table></div>').Append(LF);
    if Length(pFindings) > LISTED_FINDINGS then
      SB.Append('<p class="sub">and ').Append(Number(Length(pFindings) - LISTED_FINDINGS)).Append(' more</p>').Append(LF);
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

function ChangesHtml(pProject: TTeamProject): string;
begin
  var Now:= pProject.Latest;
  if pProject.Points.Count = 1 then
    Exit('<h2>New and fixed</h2>' + LF + '<p class="sub">This is the first revision: there is nothing to compare it with.</p>' + LF);
  var Previous:= pProject.Points[pProject.Points.Count - 2];
  if not Now.Compared then
    Exit('<h2>New and fixed</h2>' + LF + '<p>Not compared with the previous revision ' + RevisionHtml(Previous) + ': ' +
      HtmlEscape(Now.BreakReason) + '.</p>' + LF);
  Result:= '<h2>New since ' + RevisionHtml(Previous) + ' (' + Number(Length(Now.Added)) + ')</h2>' + LF +
    (if Now.Added = nil then '<p class="sub">No new finding.</p>' + LF else FindingsTable(Now.Added)) +
    '<h2>Fixed since ' + RevisionHtml(Previous) + ' (' + Number(Length(Now.Fixed)) + ')</h2>' + LF +
    (if Now.Fixed = nil then '<p class="sub">No finding was fixed.</p>' + LF else FindingsTable(Now.Fixed));
  if Now.NewlyAccepted > 0 then
    Result:= Result + '<p class="sub">' + Plural(Now.NewlyAccepted, 'finding') + ' of the previous revision ' +
      (if Now.NewlyAccepted = 1 then 'is' else 'are') + ' now accepted.</p>' + LF;
end;

function TopTable(const pTitle, pColumn: string; const pRows: TArray<TPair<string, Integer>>): string;
begin
  Result:= '<div><h2>' + pTitle + '</h2>' + LF;
  if pRows = nil then
    Exit(Result + '<p class="sub">No open finding.</p></div>' + LF);
  Result:= Result + '<div class="scroll"><table><thead><tr><th>' + pColumn +
    '</th><th class="n">Open</th><th></th></tr></thead><tbody>' + LF;
  for var I:= 0 to Min(High(pRows), TOP_ROWS - 1) do
    Result:= Result + '<tr><td class="path">' + HtmlEscape(pRows[I].Key) + '</td><td class="n">' + Number(pRows[I].Value) +
      '</td><td class="barcell"><span class="bar" style="width:' + Coord(PERCENT * pRows[I].Value / pRows[0].Value) +
      '%"></span></td></tr>' + LF;
  Result:= Result + '</tbody></table></div>' + LF;
  if Length(pRows) > TOP_ROWS then
    Result:= Result + '<p class="sub">and ' + Number(Length(pRows) - TOP_ROWS) + ' more</p>' + LF;
  Result:= Result + '</div>' + LF;
end;

{ every revision, the newest first: the table behind the charts }
function RevisionsHtml(pProject: TTeamProject): string;
begin
  var HasCoverage:= False;
  var HasAuthor:= False;
  for var Point in pProject.Points do
  begin
    HasCoverage:= HasCoverage or Point.Bundle.Coverage.HasData;
    HasAuthor:= HasAuthor or (Point.Bundle.Author <> '');
  end;
  var SB:= TStringBuilder.Create;
  try
    SB.Append('<h2>Revisions</h2>').Append(LF).Append('<div class="scroll"><table><thead><tr><th>Commit time (UTC)</th><th>Revision</th>')
      .Append(if HasAuthor then '<th>Author</th>' else '');
    for var Title in SEVERITY_TITLE do
      SB.Append('<th class="n">').Append(Title).Append('</th>');
    SB.Append('<th class="n">Open</th><th class="n">New</th><th class="n">Fixed</th><th class="n">Accepted</th>')
      .Append(if HasCoverage then '<th class="n">Coverage</th>' else '').Append('<th class="n">Lines</th><th>Engine</th></tr></thead><tbody>').Append(LF);
    for var I:= pProject.Points.Count - 1 downto 0 do
    begin
      var Point:= pProject.Points[I];
      SB.Append('<tr><td class="nw">').Append(TimeText(Point.Bundle.CommitTime, False)).Append('</td><td class="nw">')
        .Append(RevisionHtml(Point)).Append('</td>');
      if HasAuthor then
        SB.Append('<td>').Append(HtmlEscape(Point.Bundle.Author)).Append('</td>');
      for var Count in Point.Counts do
        SB.Append('<td class="n">').Append(Number(Count)).Append('</td>');
      SB.Append('<td class="n">').Append(Number(Point.Open)).Append('</td><td class="n">')
        .Append(if Point.Compared then Number(Length(Point.Added)) else DASH).Append('</td><td class="n">')
        .Append(if Point.Compared then Number(Length(Point.Fixed)) else DASH).Append('</td><td class="n">')
        .Append(Number(Point.Accepted)).Append('</td>');
      if HasCoverage then
        SB.Append('<td class="n">').Append(if Point.Bundle.Coverage.HasData then PercentText(CoverageOf(Point.Bundle.Coverage)) else DASH)
          .Append('</td>');
      SB.Append('<td class="n">').Append(Number(Point.CodeLines)).Append('</td><td class="nw">')
        .Append(HtmlEscape(Point.Bundle.EngineVersion)).Append('</td></tr>').Append(LF);
    end;
    Result:= SB.Append('</tbody></table></div>').Append(LF).ToString;
  finally
    SB.Free;
  end;
end;

function ProjectHtml(pProject: TTeamProject): string;
begin
  var Now:= pProject.Latest;
  Result:= PageHead(pProject.Title, '../') + '<p><a href="../index.html">All projects</a></p>' + LF +
    '<h1>' + HtmlEscape(pProject.Title) + '</h1>' + LF +
    '<p class="sub">Revision ' + RevisionHtml(Now) + ' of ' + TimeText(Now.Bundle.CommitTime, False) + ' UTC' +
    (if Now.Bundle.Author <> '' then ', by ' + HtmlEscape(Now.Bundle.Author) else '') + '; drag-lint ' +
    HtmlEscape(Now.Bundle.EngineVersion) + ', ' + Plural(Now.Bundle.RuleCount, 'rule') +
    (if Now.Bundle.HasLibrary then '' else ', no library index') + '</p>' + LF +
    TilesHtml(pProject) + TrendHtml(pProject) +
    ChangesHtml(pProject) +
    '<div class="pair">' + LF + TopTable('Rules with the most open findings', 'Rule', pProject.Rules) +
    TopTable('Units with the most open findings', 'Unit', pProject.Units) + '</div>' + LF +
    RevisionsHtml(pProject) +
    PageFoot('A finding is the same one while its rule, file and line text stay the same: an edited line counts as one fixed and ' +
      'one new finding. Accepted: a dl:ok marker or an ignore directive in the source.');
end;

{ ---- the project list ---- }

function ProjectRow(pProject: TTeamProject): string;
begin
  var Now:= pProject.Latest;
  var Change: string:= DASH;
  if Now.Compared then
    Change:= '<span class="' + (if Now.Added = nil then 'sub' else 'bad') + '">' + Number(Length(Now.Added)) + ' new</span>, ' +
      '<span class="' + (if Now.Fixed = nil then 'sub' else 'good') + '">' + Number(Length(Now.Fixed)) + ' fixed</span>'
  else if Now.BreakReason <> '' then
    Change:= '<span class="sub">checked differently</span>';
  Result:= '<tr><td><a href="' + pProject.Url + '">' + HtmlEscape(pProject.Name) + '</a>' +
    (if pProject.Branch <> '' then ' <span class="sub">' + HtmlEscape(pProject.Branch) + '</span>' else '') + '</td>' +
    '<td class="n">' + Number(Now.Open) + '</td><td class="nw">' + Change + '</td><td>' + SparkHtml(pProject) + '</td><td class="n">' +
    Number(Now.Counts[tsError]) + '</td><td class="n">' + Number(Now.Counts[tsWarning]) + '</td><td class="nw">' +
    RevisionHtml(Now) + '</td><td class="nw">' + TimeText(Now.Bundle.CommitTime, True) + '</td></tr>' + LF;
end;

function IndexHtml(const pProjects: TObjectList<TTeamProject>; const pUnreadable: TArray<string>): string;
begin
  Result:= PageHead('Project results', '') + '<h1>Project results</h1>' + LF +
    '<p class="sub">What drag-lint found in ' + Plural(pProjects.Count, 'project') + ', at the latest revision of each.</p>' + LF +  // dl:ok argument-narrows@126e -- REVIEWED 2026-12-21 v210 INTLINT: a list/collection Count of an in-memory structure, far below MaxInt; the narrowing cannot truncate here
    '<div class="scroll list"><table><thead><tr><th>Project</th><th class="n">Open</th><th>Since the previous</th><th>Trend</th>' +
    '<th class="n">Errors</th><th class="n">Warnings</th><th>Revision</th><th>Date</th></tr></thead><tbody>' + LF;
  for var Project in pProjects do
    Result:= Result + ProjectRow(Project);  // dl:ok concat-in-loop@fd13 -- REVIEWED 2026-12-20 a few short rows: one per break, per project or at most TOP_ROWS
  Result:= Result + '</tbody></table></div>' + LF;
  if pUnreadable <> nil then
  begin
    Result:= Result + '<h2>Results that could not be read</h2>' + LF + '<ul class="notes">' + LF;
    for var Line in pUnreadable do
      Result:= Result + '<li>' + HtmlEscape(Line) + '</li>' + LF;
    Result:= Result + '</ul>' + LF;
  end;
  Result:= Result + PageFoot('Made by drag-lint team-site from the results in the store.');
end;

{ ---- the run ---- }

constructor TTeamSiteRun.Create(const pStore, pOutDir: string);
begin
  inherited Create;
  FStore:= pStore;
  FOutDir:= pOutDir;
  FProjects:= TObjectList<TTeamProject>.Create(True);
  FOwnFiles:= TDictionary<string, Boolean>.Create;
end;

destructor TTeamSiteRun.Destroy;
begin
  FOwnFiles.Free;
  FProjects.Free;
  inherited Destroy;
end;

procedure TTeamSiteRun.PrepareOutDir;
begin
  if StartsText(IncludeTrailingPathDelimiter(FOutDir), IncludeTrailingPathDelimiter(FStore)) then
    raise ETeamSiteOutDir.Create('--output must not be the store or a folder above it: ' + FOutDir);
  if TDirectory.Exists(FOutDir) and (Length(TDirectory.GetFileSystemEntries(FOutDir)) > 0) and
     not TFile.Exists(TPath.Combine(FOutDir, TEAM_SITE_MARKER)) then
    raise ETeamSiteOutDir.CreateFmt('%s is not empty and holds no %s: give an empty or new folder (nothing was written)',
      [FOutDir, TEAM_SITE_MARKER]);
end;

{ the readable bundles in page order: project, branch, commit time, revision }
function TTeamSiteRun.FindSources: TArray<TTeamSource>;
begin
  if not TDirectory.Exists(FStore) then
    raise ETeamSite.Create('the store does not exist: ' + FStore);
  var Files:= TDirectory.GetFiles(FStore, '*' + TEAM_BUNDLE_EXT, TSearchOption.soAllDirectories);
  TArray.Sort<string>(Files);
  var List:= TList<TTeamSource>.Create;
  try
    for var FileName in Files do
    begin
      var Source: TTeamSource;
      Source.Path:= FileName;
      var Why: string;
      if LoadTeamBundle(FileName, True, Source.Header, Why) then
        List.Add(Source)
      else
        FResult.Unreadable:= FResult.Unreadable + [ExtractFileName(FileName) + ': ' + Why];
    end;
    Result:= List.ToArray;
  finally
    List.Free;
  end;
  TArray.Sort<TTeamSource>(Result, TComparer<TTeamSource>.Construct(
    function(const pLeft, pRight: TTeamSource): Integer
    begin
      Result:= CompareText(pLeft.Header.Project, pRight.Header.Project);
      if Result = 0 then
        Result:= CompareText(pLeft.Header.Branch, pRight.Header.Branch);
      if Result = 0 then
        Result:= CompareStr(pLeft.Header.CommitTime, pRight.Header.CommitTime);
      if Result = 0 then
        Result:= CompareStr(pLeft.Header.Revision, pRight.Header.Revision);
    end));
end;

{ reads the bundles one by one; at most two of them hold their findings at a time }
procedure TTeamSiteRun.Load;
begin
  var Before: TArray<TTeamFinding>:= nil;
  var Project: TTeamProject:= nil;
  for var Source in FindSources do
  begin
    var Bundle: TTeamBundle;
    var Why: string;
    if not LoadTeamBundle(Source.Path, False, Bundle, Why) then
    begin
      FResult.Unreadable:= FResult.Unreadable + [ExtractFileName(Source.Path) + ': ' + Why];
      Continue;
    end;
    Inc(FResult.Bundles);
    if (Project = nil) or not SameText(Project.Name, Bundle.Project) or not SameText(Project.Branch, Bundle.Branch) then
    begin
      Project:= TTeamProject.Create(Bundle);
      FProjects.Add(Project);
    end;
    var Point:= TTeamPoint.Create;
    if Project.Points.Count > 0 then
    begin
      Point.BreakReason:= BreakBetween(Project.Latest.Bundle, Bundle);
      if Point.BreakReason = '' then
        Compare(Point, Before, Bundle.Findings);
    end;
    Project.Points.Add(Point);
    for var Finding in Bundle.Findings do
      if Finding.Accepted then
        Inc(Point.Accepted)
      else
        Inc(Point.Counts[SeverityOf(Finding)]);
    Point.CodeLines:= Bundle.MetricTotal(METRIC_CODE_LINES);
    Before:= Bundle.Findings;
    Project.Rules:= TopOf(Before, True);
    Project.Units:= TopOf(Before, False);
    Bundle.Findings:= nil;
    Bundle.MetricsLine:= '';
    Point.Bundle:= Bundle;
  end;
  if FProjects.Count = 0 then
    raise ETeamSite.Create('no readable bundle in ' + FStore + (if FResult.Unreadable = nil then
      ': write one with drag-lint team-export' else ' (' + string.Join('; ', FResult.Unreadable) + ')'));
end;

{ writes one page as UTF-8 unless the file already holds these bytes }
procedure TTeamSiteRun.Emit(const pRelative, pText: string);
begin
  var Path:= TPath.Combine(FOutDir, pRelative.Replace('/', PathDelim));
  FOwnFiles.AddOrSetValue(LowerCase(Path), True);
  var Bytes:= TEncoding.UTF8.GetBytes(pText);
  if TFile.Exists(Path) then
  begin
    var Old:= TFile.ReadAllBytes(Path);
    if (Length(Old) = Length(Bytes)) and CompareMem(Pointer(Old), Pointer(Bytes), Length(Bytes)) then
      Exit;
  end;
  TDirectory.CreateDirectory(ExtractFileDir(Path));
  TFile.WriteAllBytes(Path, Bytes);
  Inc(FResult.Written);
end;

procedure TTeamSiteRun.RemoveStalePages;
begin
  for var FileName in TDirectory.GetFiles(TPath.Combine(FOutDir, PROJECTS_DIR), '*' + HTML_EXT) do
    if not FOwnFiles.ContainsKey(LowerCase(FileName)) then
    begin
      TFile.Delete(FileName);
      Inc(FResult.Removed);
    end;
end;

function TTeamSiteRun.Execute: TTeamSiteResult;
begin
  PrepareOutDir;
  Load;
  Emit(TEAM_SITE_MARKER, 'drag-lint team-site' + LF);
  Emit(CSS_FILE, CSS);
  for var Project in FProjects do
    Emit(Project.Url, ProjectHtml(Project));
  Emit('index' + HTML_EXT, IndexHtml(FProjects, FResult.Unreadable));
  RemoveStalePages;
  FResult.Projects:= FProjects.Count;  // dl:ok assignment-narrows@88c7 -- REVIEWED 2026-12-21 v210 INTLINT: a list/collection Count of an in-memory structure, far below MaxInt; the narrowing cannot truncate here
  Result:= FResult;
end;

function GenerateTeamSite(const pStore, pOutDir: string): TTeamSiteResult;
begin
  var Run:= TTeamSiteRun.Create(pStore, pOutDir);
  try
    Result:= Run.Execute;
  finally
    Run.Free;
  end;
end;

end.
