unit DRagLint.Site.Chart;

{ drag-lint 1.60 -- lane SITE (G-77 S3): the one chart of each site page. A unit page draws its uses (who uses it
  on the left, what it uses on the right); a class / interface page draws its direct ancestors on the left and its
  direct descendants on the right. Every node but the focus links to its sibling page (the site's recentre is a
  link, spec 5); the focus links draglint:// to its declaration (open without a host, DOC-R1). The layout is
  Graphviz -Tsvg, many graphs per dot.exe process, and the DOT text is built in a fixed order, so the same input
  gives the same SVG bytes. }

interface

uses
  System.SysUtils;

const
  /// <summary>At most this many nodes per side; the rest is one "+N more" node.</summary>
  SITE_CHART_CAP = 30;
  /// <summary>Graphs per dot.exe process (keeps the command line far below its 32767-character limit).</summary>
  SITE_CHART_BATCH = 100;

type
  /// <summary>A chart could not be laid out.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Site.Chart.RenderSiteCharts (DRagLint.Site.Chart.pas), DRagLint.Site.Generator.TSiteRun.LayOutCharts (DRagLint.Site.Generator.pas) ?</para>
  /// <para>Used in units: DRagLint.Site.Chart, DRagLint.Site.Generator</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  ESiteChart = class(Exception);

  /// <summary>One node of a site chart.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Site.Chart.pas) ?, DRagLint.Explorer.Wiki.TExplorerWiki.AreaChart.Node (DRagLint.Explorer.Wiki.pas), DRagLint.Site.Chart.AddSide (DRagLint.Site.Chart.pas) ?, DRagLint.Site.Chart.NodeLine (DRagLint.Site.Chart.pas) ?, DRagLint.Site.Generator.TSiteRun.ChartOf.Node (DRagLint.Site.Generator.pas) ? (+1 more)</para>
  /// <para>Used in units: DRagLint.Explorer.Wiki, DRagLint.Site.Chart, DRagLint.Site.Generator</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSiteChartNode = record
    /// <summary>The node text.</summary>
    Caption: string;
    /// <summary>The link (a sibling page relative to the page, or a draglint:// URI); '' = no link.</summary>
    Url: string;
    /// <summary>The tooltip.</summary>
    Tip: string;
    /// <summary>True draws the edge dashed (a uses entry of the implementation section).</summary>
    Dashed: Boolean;
    /// <summary>True draws the node grey: a unit or type outside the project (no page of its own).</summary>
    Outside: Boolean;
  end;

  /// <summary>One site chart: a focus, the nodes on its left and the nodes on its right.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Explorer.Wiki.pas) ?, declaration (DRagLint.Site.Chart.pas) ?, DRagLint.Explorer.Wiki.TExplorerWiki.AreaChart (DRagLint.Explorer.Wiki.pas), DRagLint.Site.Generator.TSiteRun.ChartOf (DRagLint.Site.Generator.pas), DRagLint.Site.Generator.TSiteRun.CollaborationChart (DRagLint.Site.Generator.pas) (+4 more)</para>
  /// <para>Used in units: DRagLint.Explorer.Wiki, DRagLint.Site.Chart, DRagLint.Site.Generator, DRagLint.Site.Wiki</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSiteChart = record
    /// <summary>The page's own symbol.</summary>
    Focus: TSiteChartNode;
    /// <summary>The caption above the left nodes.</summary>
    LeftTitle: string;
    /// <summary>The caption above the right nodes.</summary>
    RightTitle: string;
    /// <summary>The left nodes, in drawing order (edges run left node -> focus).</summary>
    Left: TArray<TSiteChartNode>;
    /// <summary>The right nodes, in drawing order (edges run focus -> right node).</summary>
    Right: TArray<TSiteChartNode>;
    /// <summary>True draws every arrow head at the edge's start (an inheritance chart: child points at parent).</summary>
    BackArrows: Boolean;
  end;

/// <summary>The DOT text of a site chart.</summary>
/// <param name="pChart">The chart.</param>
/// <returns>A digraph, left to right; each side capped at SITE_CHART_CAP nodes plus one "+N more" node.</returns>
/// <remarks>
/// Pure; the same chart gives the same text.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Site.Generator.TSiteRun.LayOutCharts (DRagLint.Site.Generator.pas)</para>
/// <para>Calls: DRagLint.Site.Chart.AddSide, DRagLint.Site.Chart.NodeLine, DRagLint.Site.Chart.SideStyle, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0</para>
/// <para>Returns: SB.ToString</para>
/// <seealso cref="DRagLint.Site.Chart.AddSide"/>
/// <seealso cref="DRagLint.Site.Chart.NodeLine"/>
/// <seealso cref="DRagLint.Site.Chart.SideStyle"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SiteChartDot(const pChart: TSiteChart): string;

/// <summary>Lays out many DOT texts as SVG fragments for HTML pages, a batch of graphs per dot.exe process.</summary>
/// <param name="pDotExe">The resolved dot.exe.</param>
/// <param name="pDots">The graphs.</param>
/// <param name="pWorkDir">An existing scratch folder the call writes &lt;i&gt;.dot / &lt;i&gt;.dot.svg into (the
/// caller removes it).</param>
/// <param name="pWorkers">At most this many dot.exe processes at once.</param>
/// <returns>One SVG element per graph, in pDots order (everything before &lt;svg removed, LF line ends).</returns>
/// <exception cref="ESiteChart">dot could not be started, exited non-zero, or wrote no SVG for a graph.</exception>
/// <remarks>
/// dot.exe pays a fixed start-up cost per process (seconds on a loaded machine), so graphs are laid out
/// SITE_CHART_BATCH at a time with -O; each graph's SVG depends only on its own text, so the batching never changes
/// a byte. Most of that start-up cost is the font map; the call turns on the persistent font cache first
/// (DRagLint.Charts.Dot.UseDotFontCache, same SVG bytes).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Site.Generator.TSiteRun.LayOutCharts (DRagLint.Site.Generator.pas)</para>
/// <para>Calls: DRagLint.Charts.Dot.UseDotFontCache, DRagLint.Site.Chart.RunBatch, System.Math.Min/2, System.SysUtils.Exception.Create/1, System.SysUtils.Exception.CreateFmt, System.SysUtils.IntToStr/1, System.SysUtils.TEncoding.GetBytes/1, System.SysUtils.TEncoding.GetUTF8, System.SysUtils.TStringHelper.IndexOf/1, System.SysUtils.TStringHelper.Replace/2, System.SysUtils.TStringHelper.Substring/1, System.SysUtils.TStringHelper.TrimRight/0, System.Threading.TThreadPool.Create/0, System.Threading.TThreadPool.SetMaxWorkerThreads, System.Threading.TThreadPool.SetMinWorkerThreads</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Charts.Dot.UseDotFontCache"/>
/// <seealso cref="DRagLint.Site.Chart.RunBatch"/>
/// <seealso cref="System.Math.Min"/>
/// <seealso cref="System.SysUtils.Exception.Create"/>
/// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RenderSiteCharts(const pDotExe: string; const pDots: TArray<string>; const pWorkDir: string;
  pWorkers: Integer): TArray<string>;

implementation

uses
  System.IOUtils, System.Classes, System.Math, System.Threading, DRagLint.Charts.Process, DRagLint.Charts.Dot;

const
  LF = #10;
  DOT_TIMEOUT_MS = 600000;
  FOCUS_FILL = '#E2F1EF';
  FOCUS_LINE = '#0F766E';
  LEFT_FILL = '#EDF2FF';
  LEFT_LINE = '#3B5BDB';
  RIGHT_FILL = '#FEF6EC';
  RIGHT_LINE = '#B45309';
  MORE_INK = '#6B7280';
  OUTSIDE_FILL = '#F3F4F6';
  OUTSIDE_LINE = MORE_INK;
  EDGE_INK = '#8A94A6';
  SVG_START = '<svg';
  DOT_EXT = '.dot';
  SVG_EXT = '.svg';

type
  { the two colours of one side }
  TSideStyle = record
    Line, Fill: string;
  end;

function SideStyle(const pLine, pFill: string): TSideStyle;
begin
  Result.Line:= pLine;
  Result.Fill:= pFill;
end;

{ a DOT double-quoted string: backslash and quote escaped, line ends as spaces, 7-bit ASCII }
function DotString(const pText: string): string;
begin
  var SB:= TStringBuilder.Create;
  try
    SB.Append('"');
    for var C in pText do
      case C of
        '\': SB.Append('\\');
        '"': SB.Append('\"');
        #10, #13, #9: SB.Append(' ');
      else
        if (C < #32) or (C > #126) then
          SB.Append('?')
        else
          SB.Append(C);
      end;
    SB.Append('"');
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

function NodeLine(const pId: string; const pNode: TSiteChartNode; const pStyle: TSideStyle;
  const pExtra: string): string;
begin
  var Style:= if pNode.Outside then SideStyle(OUTSIDE_LINE, OUTSIDE_FILL) else pStyle;
  Result:= '  ' + pId + ' [label=' + DotString(pNode.Caption) + ', color="' + Style.Line + '", fillcolor="' +
    Style.Fill + '"';
  if pNode.Url <> '' then
    Result:= Result + ', href=' + DotString(pNode.Url) + ', target="_top"';
  if pNode.Tip <> '' then
    Result:= Result + ', tooltip=' + DotString(pNode.Tip);
  Result:= Result + pExtra + '];' + LF;
end;

procedure AddSide(pSB: TStringBuilder; const pSide, pTitle: string; const pNodes: TArray<TSiteChartNode>;
  const pStyle: TSideStyle; pIsLeft, pBack: Boolean);
begin
  if Length(pNodes) = 0 then
    Exit;
  pSB.Append('  subgraph cluster_').Append(pSide).Append(' {').Append(LF);
  pSB.Append('    label=').Append(DotString(pTitle)).Append('; fontname="Segoe UI"; fontsize=12; fontcolor="')
    .Append(pStyle.Line).Append('"; color="').Append(pStyle.Line).Append('"; style="rounded,dashed";').Append(LF);
  var Shown:= Min(Length(pNodes), SITE_CHART_CAP);
  for var I:= 0 to Shown - 1 do
    pSB.Append('  ').Append(NodeLine(pSide + IntToStr(I + 1), pNodes[I], pStyle, ''));
  if Length(pNodes) > Shown then
    pSB.Append('    ').Append(pSide).Append('_more [label=')
      .Append(DotString(Format('+%d more (listed on this page)', [Length(pNodes) - Shown])))
      .Append(', shape=plaintext, style="", fontcolor="').Append(MORE_INK).Append('"];').Append(LF);
  pSB.Append('  }').Append(LF);
  for var I:= 0 to Shown - 1 do
  begin
    var Id:= pSide + IntToStr(I + 1);
    if pIsLeft then
      pSB.Append('  ').Append(Id).Append(' -> focus')
    else
      pSB.Append('  focus -> ').Append(Id);
    var Attrs:= '';
    if pNodes[I].Dashed then
      Attrs:= 'style=dashed';
    if pBack then
      Attrs:= Attrs + (if Attrs <> '' then ', ' else '') + 'dir=back';
    if Attrs <> '' then
      pSB.Append(' [').Append(Attrs).Append(']');
    pSB.Append(';').Append(LF);
  end;
  if Length(pNodes) > Shown then
    if pIsLeft then
      pSB.Append('  ').Append(pSide).Append('_more -> focus [style=invis];').Append(LF)
    else
      pSB.Append('  focus -> ').Append(pSide).Append('_more [style=invis];').Append(LF);
end;

function SiteChartDot(const pChart: TSiteChart): string;
begin
  var SB:= TStringBuilder.Create;
  try
    SB.Append('digraph site {').Append(LF);
    SB.Append('  rankdir=LR; bgcolor="transparent"; nodesep=0.2; ranksep=0.9;').Append(LF);
    SB.Append('  node [shape=box, style="rounded,filled", fontname="Consolas", fontsize=12, penwidth=1.4];')
      .Append(LF);
    SB.Append('  edge [color="').Append(EDGE_INK).Append('", arrowsize=0.7, penwidth=1.2];').Append(LF);
    AddSide(SB, 'left', pChart.LeftTitle, pChart.Left, SideStyle(LEFT_LINE, LEFT_FILL), True, pChart.BackArrows);
    SB.Append(NodeLine('focus', pChart.Focus, SideStyle(FOCUS_LINE, FOCUS_FILL), ', penwidth=2.4, fontsize=14'));
    AddSide(SB, 'right', pChart.RightTitle, pChart.Right, SideStyle(RIGHT_LINE, RIGHT_FILL), False,
      pChart.BackArrows);
    SB.Append('}').Append(LF);
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

{ one dot.exe over pFiles (each writes <file>.svg); '' when it exited 0, else why not }
function RunBatch(const pDotExe: string; const pFiles: TArray<string>): string;
begin
  Result:= '';
  var Cmd:= QuoteArg(pDotExe) + ' -Tsvg -O';
  for var F in pFiles do
    Cmd:= Cmd + ' ' + QuoteArg(F);
  var Run: TProcessResult;
  if not RunCapture(Cmd, '', DOT_TIMEOUT_MS, Run) then
    Exit('dot could not be started: ' + pDotExe);
  if Run.ExitCode <> 0 then
    Result:= Format('dot exited %d: %s', [Run.ExitCode, Run.StdErr.Trim]);
end;

function RenderSiteCharts(const pDotExe: string; const pDots: TArray<string>; const pWorkDir: string;
  pWorkers: Integer): TArray<string>;
begin
  var N:= Length(pDots);
  SetLength(Result, N);
  if N = 0 then
    Exit;
  UseDotFontCache(pDotExe, '');
  for var I:= 0 to N - 1 do
    TFile.WriteAllBytes(TPath.Combine(pWorkDir, IntToStr(I) + DOT_EXT), TEncoding.UTF8.GetBytes(pDots[I]));
  var Batches:= (N + SITE_CHART_BATCH - 1) div SITE_CHART_BATCH;
  var Errors: TArray<string>;
  SetLength(Errors, Batches);
  var Pool:= TThreadPool.Create;
  try
    { min first: the default minimum is the core count, and a maximum below the minimum is refused; a refused
      setting only changes how many dot.exe run at once, never the output }
    Pool.SetMinWorkerThreads(pWorkers);
    Pool.SetMaxWorkerThreads(pWorkers);
    TParallel.For(0, Batches - 1,
      procedure(pB: Integer)
      begin
        var Files: TArray<string>:= [];
        for var I:= pB * SITE_CHART_BATCH to Min(N, (pB + 1) * SITE_CHART_BATCH) - 1 do
          Files:= Files + [TPath.Combine(pWorkDir, IntToStr(I) + DOT_EXT)];
        Errors[pB]:= RunBatch(pDotExe, Files);
      end, Pool);
  finally
    Pool.Free;
  end;
  for var E in Errors do
    if E <> '' then
      raise ESiteChart.Create(E);
  for var I:= 0 to N - 1 do
  begin
    var SvgFile:= TPath.Combine(pWorkDir, IntToStr(I) + DOT_EXT + SVG_EXT);
    if not TFile.Exists(SvgFile) then
      raise ESiteChart.CreateFmt('dot wrote no SVG for graph %d (%s)', [I, SvgFile]);
    var Svg:= TFile.ReadAllText(SvgFile, TEncoding.UTF8);
    var At:= Svg.IndexOf(SVG_START);
    if At < 0 then
      raise ESiteChart.CreateFmt('dot wrote no svg element for graph %d (%s)', [I, SvgFile]);
    Result[I]:= Svg.Substring(At).Replace(#13#10, LF).TrimRight + LF;
  end;
end;

end.
