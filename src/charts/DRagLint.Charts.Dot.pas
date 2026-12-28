unit DRagLint.Charts.Dot;

{ DOT text builders and the one place Graphviz dot.exe runs, for the ported chart
  emitters. Each routine is a port of the named function in charts\src\Emit-Common.ps1
  (line numbers of 2026-10-13); the PowerShell output is the reference (spec P3/P4).

  dot.exe is not drag-lint.exe, so running it here is within spec P5. The caller resolves
  it (DRagLint.Charts.Tools.ResolveGraphvizDot) and passes the path in. }

interface

uses
  System.SysUtils;

const
  /// <summary>The ink of a note / disclosure line (the PS default -Ink / -LineInk).</summary>
  NOTE_INK = '#8A94A6';
  /// <summary>The point size of a disclosure line (the PS default -PointSize).</summary>
  NOTE_POINT_SIZE = 12;
  /// <summary>The longest output path dot.exe can open: MAX_PATH less the NUL (measured on dot 16.1).</summary>
  DOT_MAX_PATH = 259;
  /// <summary>The variable Pango reads to pick its cairo font backend ('fc' = fontconfig).</summary>
  DOT_FONT_BACKEND_VAR = 'PANGOCAIRO_BACKEND';
  /// <summary>The variable fontconfig reads for the path of its configuration file.</summary>
  DOT_FONT_CONFIG_VAR = 'FONTCONFIG_FILE';
  /// <summary>The DLLs a Graphviz bin folder must ship for the fontconfig backend (Graphviz 16 win64 does).</summary>
  DOT_FONTCONFIG_DLLS: array[0..1] of string = ('fontconfig-1.dll', 'pangoft2-1.0-0.dll');

type
  /// <summary>dot.exe failed, could not be given a usable path, or a cluster row is empty.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Charts.Dot.AddRowCluster (DRagLint.Charts.Dot.pas), DRagLint.Charts.Dot.DotRun (DRagLint.Charts.Dot.pas), DRagLint.Charts.Q.KnowledgeMap.Emit (DRagLint.Charts.Q.KnowledgeMap.pas) ?</para>
  /// <para>Used in units: DRagLint.Charts.Dot, DRagLint.Charts.Q.KnowledgeMap</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EChartsDot = class(Exception);

  /// <summary>One row of a row cluster (the PS row object: Label, Line, Href, Tip, Note).</summary>
  /// <remarks>
  /// A row with a blank Href is a NOTE row: no HREF, no TITLE, no line, but it keeps
  /// its port. Line is TEXT because the PS prints `:$($r.Line)` -- a $null line prints ':'.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Charts.Dot.NoteRow (DRagLint.Charts.Dot.pas), DRagLint.Charts.Q.Architecture.Emit (DRagLint.Charts.Q.Architecture.pas), DRagLint.Charts.Q.ChangeImpact.Emit (DRagLint.Charts.Q.ChangeImpact.pas), DRagLint.Charts.Q.ClassSurface.Emit (DRagLint.Charts.Q.ClassSurface.pas), DRagLint.Charts.Q.Consumers.TConsumersChart.NewRow (DRagLint.Charts.Q.Consumers.pas) (+56 more)</para>
  /// <para>Used in units: DRagLint.Charts.Dot, DRagLint.Charts.Q.Architecture, DRagLint.Charts.Q.ChangeImpact, DRagLint.Charts.Q.ClassSurface, DRagLint.Charts.Q.Consumers, DRagLint.Charts.Q.ContainerMap, DRagLint.Charts.Q.CrossesBoundary, DRagLint.Charts.Q.Cycles, DRagLint.Charts.Q.DataModuleMap, DRagLint.Charts.Q.Effects (+17 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDotRow = record
    /// <summary>The row text (plain text; escaped by the builder).</summary>
    Caption: string;
    /// <summary>What follows the ':' of an anchored row; '' prints a bare ':'.</summary>
    Line   : string;
    /// <summary>The row's link (already escaped, e.g. a RowHref); '' makes a note row.</summary>
    Href   : string;
    /// <summary>The tooltip (plain text; escaped by the builder).</summary>
    Tip    : string;
    /// <summary>The dimmed suffix after a middle dot; '' for none.</summary>
    Note   : string;
    /// <summary>An anchored row.</summary>
    /// <param name="pCaption">Row text.</param>
    /// <param name="pLine">1-based line printed after ':'.</param>
    /// <param name="pHref">The link.</param>
    /// <param name="pTip">The tooltip.</param>
    /// <param name="pNote">Dimmed suffix or ''.</param>
    /// <returns>The row.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.Q.Architecture.Emit (DRagLint.Charts.Q.Architecture.pas), DRagLint.Charts.Q.ChangeImpact.Emit (DRagLint.Charts.Q.ChangeImpact.pas), DRagLint.Charts.Q.ClassSurface.Emit (DRagLint.Charts.Q.ClassSurface.pas), DRagLint.Charts.Q.Consumers.TConsumersChart.NewRow (DRagLint.Charts.Q.Consumers.pas), DRagLint.Charts.Q.ContainerMap.TContainerMap.FactRow (DRagLint.Charts.Q.ContainerMap.pas) (+22 more)</para>
    /// <para>Calls: System.SysUtils.IntToStr/1</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.SysUtils.IntToStr"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Anchored(const pCaption: string; pLine: Integer; const pHref, pTip: string;
      const pNote: string = ''): TDotRow; static;
  end;

  /// <summary>The look of a row cluster (the PS Add-RowCluster style parameters).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Charts.Q.Architecture.MakeStyle (DRagLint.Charts.Q.Architecture.pas), DRagLint.Charts.Q.ChangeImpact.DepthStyle (DRagLint.Charts.Q.ChangeImpact.pas), DRagLint.Charts.Q.ClassSurface.Emit (DRagLint.Charts.Q.ClassSurface.pas), DRagLint.Charts.Q.Consumers.TConsumersChart.DrawDot (DRagLint.Charts.Q.Consumers.pas), DRagLint.Charts.Q.ContainerMap.MakeStyle (DRagLint.Charts.Q.ContainerMap.pas) (+33 more)</para>
  /// <para>Used in units: DRagLint.Charts.Dot, DRagLint.Charts.Q.Architecture, DRagLint.Charts.Q.ChangeImpact, DRagLint.Charts.Q.ClassSurface, DRagLint.Charts.Q.Consumers, DRagLint.Charts.Q.ContainerMap, DRagLint.Charts.Q.CrossesBoundary, DRagLint.Charts.Q.Cycles, DRagLint.Charts.Q.DataModuleMap, DRagLint.Charts.Q.Effects (+17 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TClusterStyle = record
    /// <summary>Cluster border colour.</summary>
    Border  : string;
    /// <summary>Cluster fill colour.</summary>
    Fill    : string;
    /// <summary>Header row background.</summary>
    Hdr     : string;
    /// <summary>Anchored row ink (PS default '#1F2933').</summary>
    RowInk  : string;
    /// <summary>Line-number and note ink (PS default NOTE_INK).</summary>
    LineInk : string;
    /// <summary>Header font face (PS default 'Segoe UI').</summary>
    FontSans: string;
    /// <summary>DOT style list (PS default 'rounded,filled').</summary>
    Style   : string;
    /// <summary>Border pen width (PS default 2).</summary>
    PenWidth: Integer;
    /// <summary>The PS defaults with the three colours the caller always passes.</summary>
    /// <param name="pBorder">Border colour.</param>
    /// <param name="pFill">Fill colour.</param>
    /// <param name="pHdr">Header background.</param>
    /// <returns>The style.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.Q.Architecture.MakeStyle (DRagLint.Charts.Q.Architecture.pas), DRagLint.Charts.Q.ChangeImpact.DepthStyle (DRagLint.Charts.Q.ChangeImpact.pas), DRagLint.Charts.Q.ClassSurface.Emit (DRagLint.Charts.Q.ClassSurface.pas), DRagLint.Charts.Q.Consumers.TConsumersChart.DrawDot (DRagLint.Charts.Q.Consumers.pas), DRagLint.Charts.Q.ContainerMap.MakeStyle (DRagLint.Charts.Q.ContainerMap.pas) (+24 more)</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Make(const pBorder, pFill, pHdr: string): TClusterStyle; static;
  end;

  /// <summary>The files one dot layout run wrote, and the anchor count of its SVG.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Charts.Dot.pas) ?, declaration (DRagLint.Charts.Question.pas) ?, DRagLint.Charts.Dot.DotLayout (DRagLint.Charts.Dot.pas), DRagLint.Charts.Q.RoundTrip.TRoundTripRun.Emit (DRagLint.Charts.Q.RoundTrip.pas), DRagLint.CLI.GraphRender.RenderGraphBundle (DRagLint.CLI.GraphRender.pas) ?</para>
  /// <para>Used in units: DRagLint.Charts.Dot, DRagLint.Charts.Q.RoundTrip, DRagLint.Charts.Question, DRagLint.CLI.GraphRender</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDotLayout = record
    /// <summary>The .dot written.</summary>
    Dot    : string;
    /// <summary>The .svg.</summary>
    Svg    : string;
    /// <summary>The .plain geometry.</summary>
    Plain  : string;
    /// <summary>The .png.</summary>
    Png    : string;
    /// <summary>The .pdf.</summary>
    Pdf    : string;
    /// <summary>How many &lt;a elements the SVG holds (regex '&lt;a[\s&gt;]', case-sensitive).</summary>
    Anchors: Integer;
  end;

/// <summary>A note row (no Href) for AddRowCluster.</summary>
/// <param name="pText">The note text (plain).</param>
/// <returns>The row.</returns>
/// <remarks>
/// Port of New-NoteRow (Emit-Common.ps1:780).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Q.Architecture.Emit (DRagLint.Charts.Q.Architecture.pas), DRagLint.Charts.Q.ChangeImpact.Emit (DRagLint.Charts.Q.ChangeImpact.pas), DRagLint.Charts.Q.ClassSurface.Emit (DRagLint.Charts.Q.ClassSurface.pas), DRagLint.Charts.Q.Consumers.TConsumersChart.AddCluster (DRagLint.Charts.Q.Consumers.pas), DRagLint.Charts.Q.ContainerMap.TContainerMap.AddNotes (DRagLint.Charts.Q.ContainerMap.pas) (+30 more)</para>
/// <para>Calls: Default</para>
/// <para>Returns: Default(TDotRow)</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function NoteRow(const pText: string): TDotRow;

/// <summary>Appends a non-anchored disclosure row to an HTML-label table being built.</summary>
/// <param name="pTable">The table builder; must not be nil.</param>
/// <param name="pText">Plain text; blank appends nothing. The '&amp;#183;' middle dot survives
/// the escape.</param>
/// <param name="pInk">Font colour.</param>
/// <param name="pPointSize">Font size.</param>
/// <remarks>
/// Port of Add-DisclosureRow (Emit-Common.ps1:771). PS trap closed: blank is
/// IsNullOrWhiteSpace (Char.IsWhiteSpace), not Delphi Trim.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Q.Architecture.FocusTable (DRagLint.Charts.Q.Architecture.pas), DRagLint.Charts.Q.ChangeImpact.Emit (DRagLint.Charts.Q.ChangeImpact.pas), DRagLint.Charts.Q.ClassSurface.Emit (DRagLint.Charts.Q.ClassSurface.pas), DRagLint.Charts.Q.Consumers.TConsumersChart.FocusLabel (DRagLint.Charts.Q.Consumers.pas), DRagLint.Charts.Q.CrossesBoundary.Emit (DRagLint.Charts.Q.CrossesBoundary.pas) (+19 more)</para>
/// <para>Calls: DRagLint.Charts.Dot.IsBlank, DRagLint.Charts.Text.XmlText, System.SysUtils.Format/2, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringHelper.Replace/2</para>
/// <seealso cref="DRagLint.Charts.Dot.IsBlank"/>
/// <seealso cref="DRagLint.Charts.Text.XmlText"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
/// <seealso cref="System.SysUtils.TStringHelper.Replace"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure AddDisclosureRow(pTable: TStringBuilder; const pText: string; const pInk: string = NOTE_INK;
  pPointSize: Integer = NOTE_POINT_SIZE);

/// <summary>Appends a rounded, label-less cluster holding one HTML-table node of rows.</summary>
/// <param name="pSb">The DOT text being built; must not be nil. Lines end CRLF (AppendLine).</param>
/// <param name="pCid">Cluster id (e.g. 'cluster_focus').</param>
/// <param name="pNid">Node id; ports are '&lt;pNid&gt;:p&lt;n&gt;'.</param>
/// <param name="pTitle">Header text (plain).</param>
/// <param name="pSubtitle">Header suffix after a middle dot (plain); '' for none.</param>
/// <param name="pRows">The rows, in order.</param>
/// <param name="pStyle">Colours and style.</param>
/// <returns>The port of every row, IN ROW ORDER (callers key their port map by ordinal).</returns>
/// <exception cref="EChartsDot">A row with a blank Caption AND a blank Href -- an empty FONT
/// is a dot syntax error, and skipping it would shift every later port.</exception>
/// <remarks>
/// Port of Add-RowCluster (Emit-Common.ps1:2849). Colours are inserted raw, as in
/// the PS; text is escaped with XmlText.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Q.Architecture.Emit (DRagLint.Charts.Q.Architecture.pas), DRagLint.Charts.Q.ChangeImpact.Emit (DRagLint.Charts.Q.ChangeImpact.pas), DRagLint.Charts.Q.ClassSurface.Emit (DRagLint.Charts.Q.ClassSurface.pas), DRagLint.Charts.Q.Consumers.TConsumersChart.DrawDot (DRagLint.Charts.Q.Consumers.pas), DRagLint.Charts.Q.ContainerMap.TContainerMap.AddClusters (DRagLint.Charts.Q.ContainerMap.pas) (+28 more)</para>
/// <para>Calls: DRagLint.Charts.Dot.IsBlank, DRagLint.Charts.Text.XmlText, System.SysUtils.Exception.CreateFmt, System.SysUtils.Format/2, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.AppendLine/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0</para>
/// <seealso cref="DRagLint.Charts.Dot.IsBlank"/>
/// <seealso cref="DRagLint.Charts.Text.XmlText"/>
/// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function AddRowCluster(pSb: TStringBuilder; const pCid, pNid, pTitle, pSubtitle: string;
  const pRows: TArray<TDotRow>; const pStyle: TClusterStyle): TArray<string>;

/// <summary>Runs dot.exe once for four outputs (svg, plain, png at 110 dpi, pdf).</summary>
/// <param name="pDotExe">The resolved dot.exe.</param>
/// <param name="pDotFile">The input .dot.</param>
/// <param name="pSvg">SVG output.</param>
/// <param name="pPlain">Plain output.</param>
/// <param name="pPng">PNG output.</param>
/// <param name="pPdf">PDF output.</param>
/// <returns>dot's own messages (stdout then stderr), Pango warnings and blank lines removed --
/// what the PS prints as '  dot: ...'.</returns>
/// <exception cref="EChartsDot">A full path over DOT_MAX_PATH; dot could not start; no SVG;
/// a non-zero exit (an SVG can be half a run).</exception>
/// <remarks>
/// Port of Invoke-DotRun (Emit-Common.ps1:2789). Stale outputs are deleted first, so
/// a failed re-run cannot find the previous picture. PS difference by design: the PS resolves
/// dot itself from the caller's $Dot; here the caller resolves it and passes the path.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Dot.DotLayout (DRagLint.Charts.Dot.pas)</para>
/// <para>Calls: DRagLint.Charts.Dot.DotMessages, DRagLint.Charts.Dot.Quoted, DRagLint.Charts.Process.RunCapture, GetLastError, System.SysUtils.DeleteFile, System.SysUtils.Exception.CreateFmt, System.SysUtils.ExpandFileName, System.SysUtils.FileExists, System.SysUtils.SysErrorMessage, System.SysUtils.TStringHelper.Join/2</para>
/// <para>Returns: DotMessages(Run)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Charts.Dot.DotMessages"/>
/// <seealso cref="DRagLint.Charts.Dot.Quoted"/>
/// <seealso cref="DRagLint.Charts.Process.RunCapture"/>
/// <seealso cref="System.SysUtils.DeleteFile"/>
/// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DotRun(const pDotExe, pDotFile, pSvg, pPlain, pPng, pPdf: string): TArray<string>;  // dl:ok unused-public-symbol@5662 -- REVIEWED 2026-11-29 REVFIX: a test seam, called from tests\charts\ChartsTests.CoreDot.pas (the two seams have 5 call sites there, found by text search); lint-all reads only the CLI project DB, which does not index tests\charts, so the callers are invisible to it -- an index-scope gap, not dead code

/// <summary>The file base name of a chart, cut when the chart's files would not fit into DOT_MAX_PATH in this folder.</summary>
/// <param name="pOutDir">Output folder.</param>
/// <param name="pBase">The wanted base name.</param>
/// <returns>pBase when it fits, else its start and a hash of the whole name. Also pBase when the folder leaves no room for
/// that: DotRun then says that the path is too long.</returns>
function FittingBaseName(const pOutDir, pBase: string): string;  // dl:ok unused-public-symbol@105b -- REVIEWED 2026-12-25 INT27: called by the test DLT.T2c1.ChartFileName, which this index does not hold

/// <summary>Writes the DOT text and lays it out once into four sibling files.</summary>
/// <param name="pDotExe">The resolved dot.exe.</param>
/// <param name="pDotText">The graph; line ends normalised to CRLF, written UTF-8 without BOM.</param>
/// <param name="pOutDir">Output folder; created when missing.</param>
/// <param name="pBase">File base name: &lt;base&gt;.dot/.svg/.plain/.png/.pdf; shortened by FittingBaseName when the paths would be too long.</param>
/// <param name="pMessages">dot's messages (see DotRun).</param>
/// <returns>The five paths and the SVG anchor count.</returns>
/// <exception cref="EChartsDot">As DotRun.</exception>
/// <exception cref="EEncodingError"><!-- drag-lint:auto exc -->via System.SysUtils.TEncoding.GetBytes</exception>
/// <remarks>
/// Port of Invoke-DotLayout (Emit-Common.ps1:2814).
/// G-77 S1 + S2, spec 3.4.2 and owner ruling Q158-G77-2 (grow at most 2:1 up to the width, then only downward):
/// a WIDE layout (wider than WIDTH_BUDGET, 1600 SVG units) is measured again (SVG-only runs) as two candidates --
/// its rank direction flipped (LR/RL to TB, TB/BT to LR), and, for a top-down text, its fan-outs staggered
/// (StaggeredFanOuts, Graphviz unflatten's rule). A candidate is kept when it is at least 10% narrower than the
/// best so far; the flip is also kept (S1) when the original is over 2:1 and the flip reaches 2:1 or is nearer
/// square. A result still over 2:1 is drawn with ratio=0.5 (labels keep their size). The .dot file holds the text
/// that was drawn. A layout no candidate narrows, and every layout up to the budget, keeps its bytes. Every dot.exe
/// run here goes through the persistent font cache (UseDotFontCache, called first; same SVG bytes).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Q.ArchDelta.Emit (DRagLint.Charts.Q.ArchDelta.pas), DRagLint.Charts.Q.Architecture.Emit (DRagLint.Charts.Q.Architecture.pas), DRagLint.Charts.Q.Butterfly.Emit (DRagLint.Charts.Q.Butterfly.pas), DRagLint.Charts.Q.ChangeCoupling.Emit (DRagLint.Charts.Q.ChangeCoupling.pas), DRagLint.CLI.GraphRender.RenderGraphBundle (DRagLint.CLI.GraphRender.pas) (+40 more)</para>
/// <para>Calls: Default, DRagLint.Charts.Dot.DotRun, DRagLint.Charts.Dot.FittingBaseName, DRagLint.Charts.Dot.FlippedRankDir, DRagLint.Charts.Dot.IsTopDown, DRagLint.Charts.Dot.MeasureLayout, DRagLint.Charts.Dot.Skew, DRagLint.Charts.Dot.StaggeredFanOuts, DRagLint.Charts.Dot.SvgSize, DRagLint.Charts.Dot.UseDotFontCache (+8 more)</para>
/// <para>Returns: Default(TDotLayout)</para>
/// <para>Complexity: 18 (cyclomatic, outer body), 69 lines (full implementation)</para>
/// <para>Mutates: pMessages (out)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Charts.Dot.DotRun"/>
/// <seealso cref="DRagLint.Charts.Dot.FittingBaseName"/>
/// <seealso cref="DRagLint.Charts.Dot.FlippedRankDir"/>
/// <seealso cref="DRagLint.Charts.Dot.IsTopDown"/>
/// <seealso cref="DRagLint.Charts.Dot.MeasureLayout"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DotLayout(const pDotExe, pDotText, pOutDir, pBase: string; out pMessages: TArray<string>): TDotLayout;

/// <summary>Wraps wide fan-outs: the leaf edges of each fan get minlen 1, 2, .., pLevels, 1, .. in turn, so the
/// leaves sit on pLevels ranks instead of one (what Graphviz unflatten -l pLevels does, kept in our own DOT
/// text).</summary>
/// <param name="pDot">The graph; one edge statement per line (`a -> b [attrs];`, ports allowed).</param>
/// <param name="pLevels">Ranks to spread the leaves over; below 2 changes nothing.</param>
/// <returns>pDot with ` [minlen=N]` (or `minlen=N, ` inside an existing attribute list) added to each staggered
/// edge whose N is above 1; pDot itself, byte for byte, when nothing is staggered.</returns>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.GetItem</exception>
/// <remarks>
/// A leaf is a node with exactly one edge. A fan is a node with at least six leaf edges out (a fan-out) or in (a
/// fan-in); smaller fans are not touched, nor is an edge that already names a minlen. A line holding an edge chain
/// (`a -> b -> c`) or an undirected edge makes the degrees uncountable, so the graph is returned unchanged.
/// Node and attribute lines are never rewritten, so the compare adapter reads the result like any chart's DOT.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Dot.DotLayout (DRagLint.Charts.Dot.pas)</para>
/// <para>Calls: DRagLint.Charts.Dot.WithMinlen, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.GetItem, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Contains, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.TStringHelper.Join/2, System.SysUtils.TStringHelper.Split/1</para>
/// <para>Returns: pDot; string.Join(#10, Lines)</para>
/// <para>Complexity: 27 (cyclomatic, outer body), 93 lines (full implementation)</para>
/// <seealso cref="DRagLint.Charts.Dot.WithMinlen"/>
/// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
/// <seealso cref="System.Generics.Collections.TDictionary.GetItem"/>
/// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
/// <!-- drag-lint:auto END -->
/// </remarks>

function StaggeredFanOuts(const pDot: string; pLevels: Integer): string;  // dl:ok unused-public-symbol@a39c -- REVIEWED 2026-11-29 REVFIX: a test seam, called from tests\charts\ChartsTests.CoreDot.pas (the two seams have 5 call sites there, found by text search); lint-all reads only the CLI project DB, which does not index tests\charts, so the callers are invisible to it -- an index-scope gap, not dead code

/// <summary>The fonts.conf that gives Graphviz's fontconfig a cache which outlives one dot.exe.</summary>
/// <param name="pFontDirs">The font folders to scan, in order.</param>
/// <param name="pCacheDir">The folder fontconfig keeps its cache in.</param>
/// <returns>A fontconfig XML document, LF line ends: one &lt;dir&gt; per folder and one &lt;cachedir&gt;, paths
/// with forward slashes and XML-escaped. Pure; the same input gives the same bytes.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Dot.UseDotFontCache (DRagLint.Charts.Dot.pas)</para>
/// <para>Calls: DRagLint.Charts.Dot.FontConfigPath</para>
/// <seealso cref="DRagLint.Charts.Dot.FontConfigPath"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DotFontConfigText(const pFontDirs: TArray<string>; const pCacheDir: string): string;  // dl:ok unused-public-symbol@176c -- REVIEWED G77S5 2026-12-01: a test seam, called from tests\charts\ChartsTests.CoreDot.pas, which the CLI project DB does not index (same index-scope gap as StaggeredFanOuts)

/// <summary>Makes every dot.exe this process starts from now on lay text out through fontconfig with a
/// persistent font cache, instead of the Win32 font map Pango builds from scratch in every process.</summary>
/// <param name="pDotExe">The resolved dot.exe; its folder must ship DOT_FONTCONFIG_DLLS.</param>
/// <param name="pRoot">The folder for fonts.conf and the cache; '' = %LOCALAPPDATA%\drag-lint\fontconfig.</param>
/// <returns>True when DOT_FONT_BACKEND_VAR is 'fc' and DOT_FONT_CONFIG_VAR names pRoot's fonts.conf (set by this
/// call or an earlier one). False, with nothing set or written, when the user already set either variable (their
/// choice wins: PANGOCAIRO_BACKEND=win32 turns the cache off), when the Graphviz build has no fontconfig, or when
/// fonts.conf could not be written.</returns>
/// <remarks>
/// G77 S5, measured 2026-12-01 on dot 16.1 win64: under load a two-node chart took 13.4 s, 12.2 s of it between
/// the plugin load and the first font being resolved (Pango's Win32 font map enumerating every installed font); at
/// rest 1.6-2.2 s per dot.exe through Win32 against 0.09-0.5 s through the warm cache (the first run builds it,
/// ~2 s). SVG and -Tplain bytes are identical either way (pinned by ChartsTests.CoreDot.FontCacheKeepsTheSvgBytes);
/// PNG anti-aliasing and PDF font subsets differ, as PDF already differs run to run. fontconfig rescans by itself
/// when a font folder changes. The variables are process-wide and are inherited by every child process; only
/// dot.exe reads them. Thread-safe (fonts.conf is written under a lock); idempotent.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Dot.DotLayout (DRagLint.Charts.Dot.pas), DRagLint.Site.Chart.RenderSiteCharts (DRagLint.Site.Chart.pas)</para>
/// <para>Calls: DRagLint.Charts.Dot.DotFontConfigText, DRagLint.Charts.Dot.DotShipsFontconfig, DRagLint.Charts.Dot.SystemFontDirs, DRagLint.Charts.Dot.WriteFontConf, PChar, SetEnvironmentVariable, System.SysUtils.GetEnvironmentVariable, System.SysUtils.SameText/2</para>
/// <para>Returns: True; False</para>
/// <seealso cref="DRagLint.Charts.Dot.DotFontConfigText"/>
/// <seealso cref="DRagLint.Charts.Dot.DotShipsFontconfig"/>
/// <seealso cref="DRagLint.Charts.Dot.SystemFontDirs"/>
/// <seealso cref="DRagLint.Charts.Dot.WriteFontConf"/>
/// <seealso cref="System.SysUtils.GetEnvironmentVariable"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function UseDotFontCache(const pDotExe, pRoot: string): Boolean;

implementation

uses
  System.Classes,
  DRagLint.Core.DirWalk,
  Winapi.Windows, System.IOUtils, System.RegularExpressions, System.Character, System.StrUtils, System.Math, System.Hash,
  System.Generics.Collections, DRagLint.Charts.Text, DRagLint.Charts.Process;

const
  ROW_INK_DEFAULT = '#1F2933';
  FONT_SANS_DEFAULT = 'Segoe UI';
  STYLE_DEFAULT = 'rounded,filled';
  PEN_WIDTH_DEFAULT = 2;
  MIDDOT = '&#183;';
  ESCAPED_MIDDOT = '&amp;#183;';
  PANGO_WARNING = 'Pango-WARNING';
  ANCHOR_PATTERN = '<a[\s>]';
  PNG_DPI_SWITCH = '-Gdpi=110';
  PLACED_BY_CALLER = 'layout=nop';  // every node has its place: another rank direction changes nothing
  WAIT_FOREVER = 0;
  ASPECT_MAX = 2.0;
  ASPECT_RATIO_ATTR = '  ratio=0.5;';
  RE_VIEWBOX = 'viewBox="[\d.]+ [\d.]+ ([\d.]+) ([\d.]+)"';
  RE_RANKDIR = '\brankdir\s*=\s*"?(LR|RL|TB|BT)"?';
  G_W = 1;
  G_H = 2;
  G_DIR = 1;
  { G-77 S2 (owner Q158-G77-2): grow at most 2:1 up to the width, then only downward. A layout wider than
    WIDTH_BUDGET (SVG units at PNG_DPI_SWITCH: 1600 is ~900 px at the viewer's 9 pt label floor) is narrowed when
    a flip or a fan-out stagger makes it at least NARROWER_BY narrower. }
  WIDTH_BUDGET = 1600;
  NARROWER_BY = 0.9;
  STAGGER_MIN_LEVELS = 2;
  STAGGER_MAX_LEVELS = 4;
  FANOUT_MIN_LEAVES = 6;
  TRY_SUFFIX = '.try';
  LONGEST_EXT = '.plain';
  MIN_BASE_START = 8;  // characters of the name that must stay readable before the hash
  RE_EDGE_START = '^\s*(?:\w+|"[^"]*")(?::(?:\w+|"[^"]*"))?\s*(?:->|--)';
  RE_EDGE_LINE = '^\s*(\w+|"[^"]*")(?::(?:\w+|"[^"]*"))?\s*->\s*(\w+|"[^"]*")(?::(?:\w+|"[^"]*"))?\s*(\[.*\])?\s*;?\s*$';
  RE_MINLEN = '\bminlen\s*=';
  G_TAIL = 1;
  G_HEAD = 2;
  G_ATTRS = 3;
  LF_CHAR = #10;
  FC_BACKEND = 'fc';
  FONTS_CONF = 'fonts.conf';
  CACHE_SUBDIR = 'cache';
  FONTS_SUBDIR = 'Fonts';
  USER_FONTS_SUBDIR = 'Microsoft\Windows\Fonts';
  LOCAL_APP_DATA_VAR = 'LOCALAPPDATA';
  FONT_CACHE_SUBDIR = 'drag-lint\fontconfig';

var
  { serialises the fonts.conf write of UseDotFontCache }
  GFontLock: TObject;

function IsBlank(const pS: string): Boolean;
begin
  { [string]::IsNullOrWhiteSpace: Char.IsWhiteSpace, not Delphi Trim's <= #32 }
  for var C in pS do
    if not C.IsWhiteSpace then
      Exit(False);
  Result:= True;
end;

function Quoted(const pS: string): string;
begin
  Result:= '"' + pS + '"';
end;

class function TDotRow.Anchored(const pCaption: string; pLine: Integer; const pHref, pTip, pNote: string): TDotRow;
begin
  Result.Caption:= pCaption;
  Result.Line:= IntToStr(pLine);
  Result.Href:= pHref;
  Result.Tip:= pTip;
  Result.Note:= pNote;
end;

class function TClusterStyle.Make(const pBorder, pFill, pHdr: string): TClusterStyle;
begin
  Result.Border:= pBorder;
  Result.Fill:= pFill;
  Result.Hdr:= pHdr;
  Result.RowInk:= ROW_INK_DEFAULT;
  Result.LineInk:= NOTE_INK;
  Result.FontSans:= FONT_SANS_DEFAULT;
  Result.Style:= STYLE_DEFAULT;
  Result.PenWidth:= PEN_WIDTH_DEFAULT;
end;

function NoteRow(const pText: string): TDotRow;
begin
  Result:= Default(TDotRow);
  Result.Caption:= pText;
end;

procedure AddDisclosureRow(pTable: TStringBuilder; const pText, pInk: string; pPointSize: Integer);
begin
  if IsBlank(pText) then
    Exit;
  var Body:= XmlText(pText).Replace(ESCAPED_MIDDOT, MIDDOT);
  pTable.Append(Format('<TR><TD ALIGN="LEFT"><FONT COLOR="%s" POINT-SIZE="%d">%s</FONT></TD></TR>', [pInk, pPointSize, Body]));
end;

function AddRowCluster(pSb: TStringBuilder; const pCid, pNid, pTitle, pSubtitle: string;
  const pRows: TArray<TDotRow>; const pStyle: TClusterStyle): TArray<string>;
begin
  pSb.AppendLine(Format('  subgraph %s {', [pCid]));
  pSb.AppendLine(Format('    style="%s"; color="%s"; fillcolor="%s"; penwidth=%d;',
    [pStyle.Style, pStyle.Border, pStyle.Fill, pStyle.PenWidth]));
  pSb.AppendLine('    label=""; margin=10;');
  var HdrText:= XmlText(pTitle);
  if pSubtitle <> '' then
    HdrText:= HdrText + ' ' + MIDDOT + ' ' + XmlText(pSubtitle);
  var Tbl:= TStringBuilder.Create;
  try
    Tbl.Append('<TABLE BORDER="0" CELLBORDER="0" CELLSPACING="3" CELLPADDING="5">');
    Tbl.Append(Format('<TR><TD ALIGN="LEFT" BGCOLOR="%s"><FONT COLOR="#FFFFFF" FACE="%s" POINT-SIZE="14"><B> %s </B></FONT></TD></TR>',
      [pStyle.Hdr, pStyle.FontSans, HdrText]));
    SetLength(Result, Length(pRows));
    for var P:= 1 to Length(pRows) do
    begin
      var R:= pRows[P - 1];
      if IsBlank(R.Caption) and IsBlank(R.Href) then
        raise EChartsDot.CreateFmt('Add-RowCluster (%s): row %d is empty -- did a , $array return get wrapped in @()?', [pCid, P]);
      Result[P - 1]:= Format('%s:p%d', [pNid, P]);
      if IsBlank(R.Href) then
      begin
        Tbl.Append(Format('<TR><TD PORT="p%d" ALIGN="LEFT"><FONT COLOR="%s" POINT-SIZE="12">%s</FONT></TD></TR>',
          [P, pStyle.LineInk, XmlText(R.Caption)]));
        Continue;
      end;
      Tbl.Append(Format('<TR><TD PORT="p%d" ALIGN="LEFT" HREF="%s" TITLE="%s">', [P, R.Href, XmlText(R.Tip)]));
      Tbl.Append(Format('<FONT COLOR="%s">%s</FONT>', [pStyle.RowInk, XmlText(R.Caption)]));
      Tbl.Append(Format('  <FONT COLOR="%s" POINT-SIZE="12">:%s</FONT>', [pStyle.LineInk, R.Line]));
      if R.Note <> '' then
        Tbl.Append(Format('  <FONT COLOR="%s" POINT-SIZE="11">%s %s</FONT>', [pStyle.LineInk, MIDDOT, XmlText(R.Note)]));
      Tbl.Append('</TD></TR>');
    end;
    Tbl.Append('</TABLE>');
    pSb.AppendLine(Format('    %s [label=<%s>];', [pNid, Tbl.ToString]));
    pSb.AppendLine('  }');
  finally
    Tbl.Free;
  end;
end;

function DotMessages(const pRun: TProcessResult): TArray<string>;
begin
  Result:= [];
  for var Line in (pRun.StdOut + #10 + pRun.StdErr).Split([#10]) do
  begin
    var S:= Line.TrimRight([#13]);
    if ContainsText(S, PANGO_WARNING) or IsBlank(S) then
      Continue;
    Result:= Result + [S];
  end;
end;

function DotRun(const pDotExe, pDotFile, pSvg, pPlain, pPng, pPdf: string): TArray<string>;
begin
  for var P in [pDotFile, pSvg, pPlain, pPng, pPdf] do
  begin
    var Full:= ExpandFileName(P);
    if Length(Full) > DOT_MAX_PATH then
      raise EChartsDot.CreateFmt('output path is %d characters, over the %d that dot.exe can open ' +
        '(it is not long-path aware, so it would write NO SVG): %s -- use a shorter -OutDir/-OutRoot.',
        [Length(Full), DOT_MAX_PATH, Full]);
  end;
  for var P in [pSvg, pPlain, pPng, pPdf] do
  begin
    if System.SysUtils.DeleteFile(P) then
      Continue;
    var Err:= GetLastError;
    if (Err <> ERROR_FILE_NOT_FOUND) and (Err <> ERROR_PATH_NOT_FOUND) then
      raise EChartsDot.CreateFmt('cannot remove the previous output %s: %s', [P, SysErrorMessage(Err)]);
  end;
  var Cmd:= string.Join(' ', [Quoted(pDotExe), '-Tsvg', '-o', Quoted(pSvg), '-Tplain', '-o', Quoted(pPlain),
    '-Tpng', PNG_DPI_SWITCH, '-o', Quoted(pPng), '-Tpdf', '-o', Quoted(pPdf), Quoted(pDotFile)]);
  var Run: TProcessResult;
  if not RunCapture(Cmd, '', WAIT_FOREVER, Run) then
    raise EChartsDot.CreateFmt('dot could not be started: %s', [pDotExe]);
  Result:= DotMessages(Run);
  var Why:= if Length(Result) > 0 then ' dot said: ' + string.Join(' | ', Result) else ' dot printed nothing.';
  if not FileExists(pSvg) then
    raise EChartsDot.CreateFmt('dot produced no SVG at %s (exit %d).%s', [pSvg, Run.ExitCode, Why]);
  if Run.ExitCode <> 0 then
    raise EChartsDot.CreateFmt('dot exited %d for %s.%s', [Run.ExitCode, pDotFile, Why]);
end;

{ width and height of a written SVG, from its viewBox; False when it has none }
function SvgSize(const pSvgPath: string; out pW, pH: Double): Boolean;
begin
  var M:= TRegEx.Match(TFile.ReadAllText(pSvgPath, TEncoding.UTF8), RE_VIEWBOX);
  Result:= M.Success and TryStrToFloat(M.Groups[G_W].Value, pW, TFormatSettings.Invariant) and
    TryStrToFloat(M.Groups[G_H].Value, pH, TFormatSettings.Invariant) and (pH > 0);
end;

{ the DOT text with pLine added as the first statement of the graph (after its first '{') }
function WithGraphAttr(const pDot, pLine: string): string;
begin
  var At:= pDot.IndexOf('{');
  Result:= if At < 0 then pDot else pDot.Substring(0, At + 1) + #13#10 + pLine + pDot.Substring(At + 1);
end;

{ the DOT text with its rank direction turned a quarter: the first rankdir flipped, or rankdir=LR added to a
  graph that names none (Graphviz's default is TB) }
function FlippedRankDir(const pDot: string): string;
begin
  var M:= TRegEx.Match(pDot, RE_RANKDIR, [roIgnoreCase]);
  if not M.Success then
    Exit(WithGraphAttr(pDot, '  rankdir=LR;'));
  var Dir:= M.Groups[G_DIR].Value.ToUpper;
  var Turned:= if (Dir = 'LR') or (Dir = 'RL') then 'TB' else 'LR';
  Result:= pDot.Substring(0, M.Index - 1) + 'rankdir=' + Turned + pDot.Substring(M.Index - 1 + M.Length);
end;

{ how far a box is from square: 1 = square, 2 = 2:1 either way }
function Skew(pW, pH: Double): Double;
begin
  Result:= if pW >= pH then pW / pH else pH / pW;
end;

{ True when the graph is laid out top-down or bottom-up (no rankdir, TB or BT) }
function IsTopDown(const pDot: string): Boolean;
begin
  var M:= TRegEx.Match(pDot, RE_RANKDIR, [roIgnoreCase]);
  Result:= not M.Success or SameText(M.Groups[G_DIR].Value, 'TB') or SameText(M.Groups[G_DIR].Value, 'BT');
end;

{ the size one candidate text would be drawn at: an SVG-only run (same dpi as DotRun's) into pTry.dot / .svg,
  both removed after; False when dot draws nothing }
function MeasureLayout(const pDotExe, pDot, pTry: string; out pW, pH: Double): Boolean;
begin
  var DotFile:= pTry + '.dot';
  var SvgFile:= pTry + '.svg';
  TFile.WriteAllBytes(DotFile, TEncoding.UTF8.GetBytes(pDot));
  try
    var Run: TProcessResult;
    Result:= RunCapture(string.Join(' ', [Quoted(pDotExe), '-Tsvg', PNG_DPI_SWITCH, '-o', Quoted(SvgFile), Quoted(DotFile)]),
      '', WAIT_FOREVER, Run) and (Run.ExitCode = 0) and FileExists(SvgFile) and SvgSize(SvgFile, pW, pH);
  finally
    System.SysUtils.DeleteFile(DotFile);
    System.SysUtils.DeleteFile(SvgFile);
  end;
end;

function FittingBaseName(const pOutDir, pBase: string): string;
begin
  Result:= pBase;
  var Room:= DOT_MAX_PATH - Length(TPath.Combine(ExpandFileName(pOutDir), TRY_SUFFIX + LONGEST_EXT));
  if Length(pBase) <= Room then
    Exit;
  var Mark:= '_' + THashFNV1a32.GetHashString(pBase);
  if Room - Length(Mark) >= MIN_BASE_START then
    Result:= pBase.Substring(0, Room - Length(Mark)) + Mark;
end;

function DotLayout(const pDotExe, pDotText, pOutDir, pBase: string; out pMessages: TArray<string>): TDotLayout;
begin
  if pDotExe <> '' then
    UseDotFontCache(pDotExe, '');
  TryCreateFolder(pOutDir);
  var Base:= FittingBaseName(pOutDir, pBase);
  Result.Dot:= TPath.Combine(pOutDir, Base + '.dot');
  Result.Svg:= TPath.Combine(pOutDir, Base + '.svg');
  Result.Plain:= TPath.Combine(pOutDir, Base + '.plain');
  Result.Png:= TPath.Combine(pOutDir, Base + '.png');
  Result.Pdf:= TPath.Combine(pOutDir, Base + '.pdf');
  var Crlf:= pDotText.Replace(#13#10, #10).Replace(#10, #13#10);
  TFile.WriteAllBytes(Result.Dot, TEncoding.UTF8.GetBytes(Crlf));
  if pDotExe = '' then
  begin
    { no Graphviz: the text answer is read from the dot text; a picture of an earlier run would not belong to it }
    for var Old in [Result.Svg, Result.Plain, Result.Png, Result.Pdf] do
      if TFile.Exists(Old) then
        TFile.Delete(Old); // an old picture of our own; a wrong 'not there' only leaves it
    var Written:= Result.Dot;
    Result:= Default(TDotLayout);
    Result.Dot:= Written;
    pMessages:= [];
    Exit;
  end;
  pMessages:= DotRun(pDotExe, Result.Dot, Result.Svg, Result.Plain, Result.Png, Result.Pdf);
  var W, H: Double;
  if not Crlf.Contains(PLACED_BY_CALLER) and SvgSize(Result.Svg, W, H) and (W > WIDTH_BUDGET) then
  begin
    var Drawn:= Crlf;
    var DW:= W;
    var DH:= H;
    var TryBase:= TPath.Combine(pOutDir, Base + TRY_SUFFIX);
    { the flip: kept when clearly narrower, or (S1) when the original is over 2:1 and the flip reaches 2:1 or
      is nearer square }
    var Flipped:= FlippedRankDir(Crlf);
    var FW, FH: Double;
    if MeasureLayout(pDotExe, Flipped, TryBase, FW, FH) and ((FW < NARROWER_BY * DW) or
      ((W > ASPECT_MAX * H) and ((FW <= ASPECT_MAX * FH) or (Skew(FW, FH) < W / H)))) then
    begin
      Drawn:= Flipped;
      DW:= FW;
      DH:= FH;
    end;
    { the stagger (unflatten): only a top-down layout, where a fan-out is one wide rank; on the original and on
      the flip, the narrowest wins }
    for var Cand in [Crlf, Flipped] do
    begin
      if not IsTopDown(Cand) then
        Continue;
      var Staggered:= StaggeredFanOuts(Cand, Min(STAGGER_MAX_LEVELS, Ceil(DW / WIDTH_BUDGET)));
      var SW, SH: Double;
      if (Staggered <> Cand) and MeasureLayout(pDotExe, Staggered, TryBase, SW, SH) and (SW < NARROWER_BY * DW) then
      begin
        Drawn:= Staggered;
        DW:= SW;
        DH:= SH;
      end;
    end;
    if DW > ASPECT_MAX * DH then
      Drawn:= WithGraphAttr(Drawn, ASPECT_RATIO_ATTR);
    if Drawn <> Crlf then
    begin
      TFile.WriteAllBytes(Result.Dot, TEncoding.UTF8.GetBytes(Drawn));
      pMessages:= DotRun(pDotExe, Result.Dot, Result.Svg, Result.Plain, Result.Png, Result.Pdf);
    end;
  end;
  var Svg:= TFile.ReadAllText(Result.Svg, TEncoding.UTF8);
  Result.Anchors:= TRegEx.Matches(Svg, ANCHOR_PATTERN).Count;
end;

{ one edge line with minlen=pMinlen added: inside its attribute list when it has one, else as a new list before
  the `;`; a trailing CR is kept }
function WithMinlen(const pLine: string; pMinlen: Integer; pHasAttrs: Boolean): string;
begin
  var Attr:= 'minlen=' + IntToStr(pMinlen);
  if pHasAttrs then
    Exit(pLine.Substring(0, pLine.IndexOf('[') + 1) + Attr + ', ' + pLine.Substring(pLine.IndexOf('[') + 1));
  var Cr:= pLine.EndsWith(#13);
  var Body:= pLine.TrimRight([#13]).TrimRight;
  var Semi:= Body.EndsWith(';');
  if Semi then
    Body:= Body.Substring(0, Body.Length - 1).TrimRight;
  Result:= Body + ' [' + Attr + ']' + (if Semi then ';' else '') + (if Cr then #13 else '');
end;

function StaggeredFanOuts(const pDot: string; pLevels: Integer): string;
type
  TEdgeLine = record
    Line: Integer;
    TailId, HeadId: string;
    HasAttrs: Boolean;
    Minlen: Integer;
  end;
begin
  Result:= pDot;
  if pLevels < STAGGER_MIN_LEVELS then
    Exit;
  var Lines:= pDot.Split([#10]);
  var Edges: TArray<TEdgeLine>:= [];
  var Degree:= TDictionary<string, Integer>.Create;
  try
    for var I:= 0 to High(Lines) do
    begin
      var S:= Lines[I].TrimRight([#13]);
      { an edge statement: an edge operator before any attribute list, string or HTML label on the line }
      var Op:= S.IndexOf('->');
      if Op < 0 then
        Op:= S.IndexOf(' -- ');
      var Opener:= S.IndexOfAny(['[', '"', '<']);
      if not (TRegEx.IsMatch(S, RE_EDGE_START) or ((Op >= 0) and ((Opener < 0) or (Op < Opener)))) then
        Continue;
      var M:= TRegEx.Match(S, RE_EDGE_LINE);
      if not M.Success then
        Exit;  { a chain or an undirected edge: degrees cannot be counted }
      var E: TEdgeLine;
      E.Line:= I;
      E.TailId:= M.Groups[G_TAIL].Value;
      E.HeadId:= M.Groups[G_HEAD].Value;
      E.HasAttrs:= (M.Groups.Count > G_ATTRS) and (M.Groups[G_ATTRS].Value <> '');  { a trailing group that did not take part is not in Groups }
      E.Minlen:= 1;
      if E.HasAttrs and TRegEx.IsMatch(M.Groups[G_ATTRS].Value, RE_MINLEN) then
        E.Minlen:= 0;  { names its own minlen: never touched }
      for var Id in [E.TailId, E.HeadId] do
      begin
        var Count: Integer;
        if not Degree.TryGetValue(Id, Count) then
          Count:= 0;
        Degree.AddOrSetValue(Id, Count + 1);
      end;
      Edges:= Edges + [E];
    end;
    { fan-outs (leaf heads, grouped by tail), then fan-ins (leaf tails, grouped by head); first appearance order }
    var Changed:= False;
    for var FanIn in [False, True] do
    begin
      var Hubs:= TList<string>.Create;
      try
        for var E in Edges do
        begin
          var Hub:= if FanIn then E.HeadId else E.TailId;
          if not Hubs.Contains(Hub) then
            Hubs.Add(Hub);
        end;
        for var Hub in Hubs do
        begin
          var Fan: TArray<Integer>:= [];
          for var J:= 0 to High(Edges) do
          begin
            var Leaf:= if FanIn then Edges[J].TailId else Edges[J].HeadId;
            var Own:= if FanIn then Edges[J].HeadId else Edges[J].TailId;
            if (Own = Hub) and (Edges[J].Minlen = 1) and (Degree[Leaf] = 1) and (Degree[Hub] > 1) then
              Fan:= Fan + [J];
          end;
          if Length(Fan) < FANOUT_MIN_LEAVES then
            Continue;
          for var N:= 0 to High(Fan) do
          begin
            Edges[Fan[N]].Minlen:= N mod pLevels + 1;
            Changed:= Changed or (Edges[Fan[N]].Minlen > 1);
          end;
        end;
      finally
        Hubs.Free;
      end;
    end;
    if not Changed then
      Exit;
    for var E in Edges do
    begin
      if E.Minlen <= 1 then
        Continue;
      Lines[E.Line]:= WithMinlen(Lines[E.Line], E.Minlen, E.HasAttrs);

    end;
    Result:= string.Join(#10, Lines);
  finally
    Degree.Free;
  end;
end;

{ a path as fontconfig reads it inside XML: forward slashes, &, <, > escaped }
function FontConfigPath(const pPath: string): string;
begin
  Result:= pPath.Replace('\', '/').Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;');
end;

function DotFontConfigText(const pFontDirs: TArray<string>; const pCacheDir: string): string;
begin
  Result:= '<?xml version="1.0"?>' + LF_CHAR + '<!DOCTYPE fontconfig SYSTEM "fonts.dtd">' + LF_CHAR +
    '<!-- written by drag-lint: Graphviz text layout through fontconfig with a cache that outlives dot.exe -->' +
    LF_CHAR + '<fontconfig>' + LF_CHAR;
  for var D in pFontDirs do
    Result:= Result + '  <dir>' + FontConfigPath(D) + '</dir>' + LF_CHAR;
  Result:= Result + '  <cachedir>' + FontConfigPath(pCacheDir) + '</cachedir>' + LF_CHAR + '</fontconfig>' + LF_CHAR;
end;

{ the font folders the Win32 font map sees: the system folder and, when it exists, the per-user one }
function SystemFontDirs: TArray<string>;
begin
  var Win: array[0..MAX_PATH] of Char;
  var Len:= GetWindowsDirectory(Win, Length(Win));
  Result:= [TPath.Combine(Copy(string(Win), 1, Len), FONTS_SUBDIR)];
  var UserFonts:= TPath.Combine(GetEnvironmentVariable(LOCAL_APP_DATA_VAR), USER_FONTS_SUBDIR);
  if (GetEnvironmentVariable(LOCAL_APP_DATA_VAR) <> '') and DirectoryExists(UserFonts) then
    Result:= Result + [UserFonts];
end;

{ True when pDotExe's folder ships every DLL the fontconfig backend needs }
function DotShipsFontconfig(const pDotExe: string): Boolean;
begin
  Result:= True;
  for var Dll in DOT_FONTCONFIG_DLLS do
    Result:= Result and FileExists(ExtractFilePath(pDotExe) + Dll);
end;

{ writes pText to pConf (only when it differs); False when the folder or the file cannot be written }
function WriteFontConf(const pRoot, pConf, pText: string): Boolean;
begin
  Result:= True;
  try
    TryCreateFolder(pRoot);
    if not FileExists(pConf) or (TFile.ReadAllText(pConf, TEncoding.ASCII) <> pText) then
      TFile.WriteAllText(pConf, pText, TEncoding.ASCII);
  except
    on EInOutError do
      Result:= False;
    on EFileStreamError do
      Result:= False;
    on EOSError do
      Result:= False;
  end;
end;

function UseDotFontCache(const pDotExe, pRoot: string): Boolean;
begin
  var Root:= pRoot;
  if Root = '' then
    Root:= TPath.Combine(GetEnvironmentVariable(LOCAL_APP_DATA_VAR), FONT_CACHE_SUBDIR);
  var Conf:= TPath.Combine(Root, FONTS_CONF);
  var Backend:= GetEnvironmentVariable(DOT_FONT_BACKEND_VAR);
  var Config:= GetEnvironmentVariable(DOT_FONT_CONFIG_VAR);
  if (Backend = FC_BACKEND) and SameText(Config, Conf) then
    Exit(True);
  if (Backend <> '') or (Config <> '') or not DotShipsFontconfig(pDotExe) then
    Exit(False);
  var Text:= DotFontConfigText(SystemFontDirs, TPath.Combine(Root, CACHE_SUBDIR));
  TMonitor.Enter(GFontLock);
  try
    Result:= WriteFontConf(Root, Conf, Text) and
      SetEnvironmentVariable(PChar(DOT_FONT_CONFIG_VAR), PChar(Conf)) and
      SetEnvironmentVariable(PChar(DOT_FONT_BACKEND_VAR), PChar(FC_BACKEND));
  finally
    TMonitor.Exit(GFontLock);
  end;
end;

initialization
  GFontLock:= TObject.Create;

finalization
  GFontLock.Free;

end.
