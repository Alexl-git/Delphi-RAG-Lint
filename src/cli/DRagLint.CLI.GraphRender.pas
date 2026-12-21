unit DRagLint.CLI.GraphRender;

{ drag-lint 1.69 (lane SHOW-GRAPH) -- `--render <folder>` of the graph-shaped verbs (butterfly, reverse-calltree,
  implementors, graph, cycles): the verb's DOT text is laid out by Graphviz into a chart bundle the IDE plugin's
  "Show as Graph" opens in the drag-lint Chart window (drag-lint-view.exe / WebView2), or in the browser / as a PNG
  when that window is not available. dot.exe is found the way the charts find it (DRAGLINT_DOT, settings "dot",
  beside the engine, PATH, the Graphviz default install). }

interface

/// <summary>Lays out a DOT text into a chart bundle folder and prints where it is.</summary>
/// <param name="pDotText">The graph (the verb's --format dot output).</param>
/// <param name="pDir">The bundle folder; created when missing. It receives graph.dot, graph.svg, graph.png,
/// graph.plain, graph.pdf and index.html (the SVG inline under a title).</param>
/// <param name="pTitle">The page title (e.g. "butterfly gbase.TWorker.Leaf").</param>
/// <returns>0 = bundle written, stdout lines "BUNDLE &lt;folder&gt;", "SVG &lt;file&gt;", "PNG &lt;file&gt;";
/// 3 = Graphviz missing or failed: graph.dot is still written, stdout "DOT &lt;file&gt;", the reason on stderr.</returns>
/// <remarks>
/// Never raises; a Graphviz failure is the exit code 3, so the plugin can fall back to the .dot file.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.CallGraph.DoButterfly (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.CallGraph.DoReverseCallTree (DRagLint.CLI.CallGraph.pas), DRagLint.CLI.DoCycles (DRagLint.CLI.pas), DRagLint.CLI.DoHealthReport (DRagLint.CLI.pas), DRagLint.CLI.Graph.DoGraph (DRagLint.CLI.Graph.pas) (+1 more)</para>
/// <para>Calls: DRagLint.Charts.Dot.DotLayout, DRagLint.Charts.Tools.DragLintSettingsPath, DRagLint.Charts.Tools.ResolveGraphvizDot, DRagLint.CLI.GraphRender.InlineSvg, ParamStr, System.SysUtils.ExtractFilePath, System.SysUtils.Format/2, System.SysUtils.TEncoding.GetUTF8, System.SysUtils.TUTF8Encoding.Create/1, Writeln</para>
/// <para>Returns: 0; EXIT_NO_GRAPHVIZ</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Charts.Dot.DotLayout"/>
/// <seealso cref="DRagLint.Charts.Tools.DragLintSettingsPath"/>
/// <seealso cref="DRagLint.Charts.Tools.ResolveGraphvizDot"/>
/// <seealso cref="DRagLint.CLI.GraphRender.InlineSvg"/>
/// <seealso cref="System.SysUtils.ExtractFilePath"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RenderGraphBundle(const pDotText, pDir, pTitle: string): Integer;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.NetEncoding,
  DRagLint.Charts.Tools,  // dl:ok uses-global-census@a983 -- REVIEWED 2026-12-12 FIX-INT1: one const (the default dot.exe path) is all a renderer needs of the charts' tool finder; not a travels-together pair
  DRagLint.Charts.Dot;

const
  /// <summary>File base name of every file of the bundle.</summary>
  BUNDLE_BASE = 'graph';
  /// <summary>The exit code of a bundle Graphviz could not draw.</summary>
  EXIT_NO_GRAPHVIZ = 3;
  /// <summary>The page head; %s = the HTML-encoded title.</summary>
  PAGE_HEAD = '<!DOCTYPE html>' + sLineBreak + '<html><head><meta charset="utf-8"><title>%s</title>' +
    '<style>body{margin:8px;font-family:"Segoe UI",sans-serif}h1{font-size:14px;margin:0 0 6px 0}' +
    'svg{max-width:100%%;height:auto}</style></head><body><h1>%s</h1>' + sLineBreak;
  /// <summary>The page tail.</summary>
  PAGE_TAIL = sLineBreak + '</body></html>' + sLineBreak;

/// <summary>The SVG without its XML prolog and DOCTYPE, ready to inline into HTML.</summary>
function InlineSvg(const pSvg: string): string;
var
  At: Integer;
begin
  At:= pSvg.IndexOf('<svg');
  Result:= if At < 0 then pSvg else pSvg.Substring(At);
end;

function RenderGraphBundle(const pDotText, pDir, pTitle: string): Integer;
var
  DotExe: string;
  Layout: TDotLayout;
  Msgs: TArray<string>;
  DotFile: string;
  NoBom: TEncoding;
begin
  DotFile:= TPath.Combine(pDir, BUNDLE_BASE + '.dot');
  NoBom:= TUTF8Encoding.Create(False);
  try
  try
    TDirectory.CreateDirectory(pDir);  { raises when it cannot: the except below reports it }  // dl:ok taint-path-traversal@5b3e -- REVIEWED 2026-12-15 v169 INT-ROLL6: the folder is the operator's own --render argument of a local CLI run, no privilege crossed
    DotExe:= ResolveGraphvizDot('', DragLintSettingsPath, '', ExtractFilePath(ParamStr(0)), SHARED_DOT_DEFAULT);
    Layout:= DotLayout(DotExe, pDotText, pDir, BUNDLE_BASE, Msgs);
    var Svg:= TFile.ReadAllText(Layout.Svg, TEncoding.UTF8);  // dl:ok taint-path-traversal@7a27 -- REVIEWED 2026-12-15 v169 INT-ROLL6: the folder is the operator's own --render argument of a local CLI run, no privilege crossed
    var Title:= TNetEncoding.HTML.Encode(pTitle);
    TFile.WriteAllText(TPath.Combine(pDir, 'index.html'), Format(PAGE_HEAD, [Title, Title]) + InlineSvg(Svg) + PAGE_TAIL,  // dl:ok taint-path-traversal@aff2 -- REVIEWED 2026-12-15 v169 INT-ROLL6: the folder is the operator's own --render argument of a local CLI run, no privilege crossed
      NoBom);
    Writeln('BUNDLE ' + pDir);
    Writeln('SVG ' + Layout.Svg);
    Writeln('PNG ' + Layout.Png);
    Result:= 0;
  except
    on E: Exception do
    begin
      { a folder that could not be made gets no .dot; the stderr line below says why }
      if TDirectory.Exists(pDir) then TFile.WriteAllText(DotFile, pDotText, NoBom);  // dl:ok taint-path-traversal@8094 -- REVIEWED 2026-12-15 v169 INT-ROLL6: the folder is the operator's own --render argument of a local CLI run, no privilege crossed
      Writeln(ErrOutput, 'ERROR: --render: Graphviz could not draw the graph (' + E.ClassName + ': ' + E.Message + ')');
      Writeln('DOT ' + DotFile);
      Result:= EXIT_NO_GRAPHVIZ;
    end;
  end;
  finally
    NoBom.Free;
  end;
end;

end.
