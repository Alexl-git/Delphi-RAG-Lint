unit DRagLint.Charts.Ask;

(* One ported chart question, asked end to end in-process: the bundle that
  New-DiagramArtifact.ps1 writes and the plain answer that Ask-Report.ps1 -Plain prints.

  Ported once for every chart question; the question itself is one registered emitter
  (DRagLint.Charts.Question). The PowerShell output is the reference (spec P3): the bundle
  holds graph.dot/.svg/.plain/.png/.pdf, meta.json, index.html and xref.txt with the PS
  bytes, and the answer is Ask-Report's plain lines -- the header sentence, COMMAND,
  BUNDLE, INDEX, the CHART line and one line per row read back from graph.dot.

  The TEXT branch (round-trip): a result whose TracePath is set is a text question
  (New-DiagramArtifact.ps1:254-255 and 297-342, Ask-Report.ps1:350-354). Its document is
  moved to trace.dlgraph beside the chart drawn from it; the shell page quotes the
  document in a <pre> with every anchor whose leaf AnchorPaths names becoming a draglint://
  link (the chart, or a line saying why none could be drawn, above it); the plain answer is
  the document's lines instead of the CHART line and rows, plus a NOTE line when ChartError
  is set. A text question without a chart is not an error; a chart question without an svg
  still is. The -ServerDbPath / -SqlDbPath / -CounterpartDb parts of the regenerate
  command and of the INDEX lines ARE ported (RegenerateText, AnswerIndexLines). Index resolution
  (-Project / -In), the pairing file and the freshness check are the producer's job,
  before this unit is called.

  PS traps closed here: [regex]::Matches is case-SENSITIVE while -match / -notmatch are
  case-insensitive; WebUtility.HtmlDecode decodes numeric references (&#183; becomes a
  middle dot, which the ASCII scrub then turns into a space); [uri]::UnescapeDataString
  decodes %XX as UTF-8 and never turns '+' into a space; String.Trim trims
  Char.IsWhiteSpace, not Delphi Trim's '<= #32'; ConvertTo-Json indents by two spaces with
  CRLF and Set-Content adds a final CRLF; the shell and the xref are CRLF without a final
  line end. *)

interface

uses
  DRagLint.Charts.ReportHeader, DRagLint.Charts.Question;

type
  /// <summary>The answer to one chart question.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Charts.Ask.pas), DRagLint.Charts.Ask.AskChartQuestion (DRagLint.Charts.Ask.pas), DRagLint.Charts.Ask.DrawAnswer (DRagLint.Charts.Ask.pas)</para>
  /// <para>Used in units: DRagLint.Charts.Ask</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TAskAnswer = record
    /// <summary>The plain answer, one line per element, no line ends.</summary>
    Lines    : TArray<string>;
    /// <summary>The bundle folder.</summary>
    BundleDir: string;
  end;

/// <summary>Asks one ported chart question: emits, bundles, and reads the answer back.</summary>
/// <param name="pArgs">The question, resolved: full index path, effective caps, dot.exe.</param>
/// <returns>The plain answer and the bundle folder.</returns>
/// <exception cref="EChartsQuestion">The question is not ported.</exception>
/// <exception cref="EChartsIndex">The target names several symbols; the text lists them with file and line.</exception>
/// <remarks>
/// A bare name or a Class.Member is replaced by the one qualified name it stands for, so the bundle, its command line and the
/// chart name the same symbol.
/// Any exception the emitter raises is a refusal and propagates unchanged; a bundle
/// folder this call created is removed again when it is still empty. Not thread-safe while
/// pArgs.AllowLiveDb is set: the clone-guard override is a process environment variable.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Producer.Delphi.TDelphiProducer.Produce (DRagLint.Charts.Producer.Delphi.pas)</para>
/// <para>Calls: DRagLint.Charts.Ask.DrawAnswer, DRagLint.Charts.Ask.WithLiveDb, DRagLint.Charts.Ask.WithQualifiedTargets, DRagLint.Charts.Question.FindChartQuestion, System.SysUtils.Exception.CreateFmt</para>
/// <para>Returns: DrawAnswer(Final, Emitter)</para>
/// <seealso cref="DRagLint.Charts.Ask.DrawAnswer"/>
/// <seealso cref="DRagLint.Charts.Ask.WithLiveDb"/>
/// <seealso cref="DRagLint.Charts.Ask.WithQualifiedTargets"/>
/// <seealso cref="DRagLint.Charts.Question.FindChartQuestion"/>
/// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function AskChartQuestion(const pArgs: TQuestionArgs): TAskAnswer;

/// <summary>The bundle folder name's target part.</summary>
/// <param name="pTarget">The selection.</param>
/// <returns>pTarget with every character outside A-Z a-z 0-9 replaced by '_'.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Ask.DrawAnswer (DRagLint.Charts.Ask.pas)</para>
/// <para>Returns: TRegEx.Replace(pTarget, RE_SLUG, '_')</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function BundleSlug(const pTarget: string): string;

/// <summary>The COMMAND line of the answer header (Ask-Report's Get-ReportCommandLine).</summary>
/// <param name="pCmd">The question and its explicit arguments.</param>
/// <returns>'COMMAND &lt;id&gt; --target "t"' then --to, --project (full path) or --in (full
/// path), --depth, --cap, --surface-cap, --control, --mode, --max-rows -- each only when given
/// (--to, --project, --in, --control and --mode only when not empty).</returns>
/// <remarks>
/// CLI style since 1.56, written by BuildCommandLine (DRagLint.Charts.ReportHeader): the
/// one grammar of every carrier. --target is always written, even when empty. A line in the
/// PowerShell style of 1.55 and earlier ('-Target "t" -SurfaceCap 40') is still read by
/// ParseCommandLine and names the same question.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Ask.DrawAnswer (DRagLint.Charts.Ask.pas)</para>
/// <para>Calls: Default, DRagLint.Charts.Ask.ReportCommandText.Keep, DRagLint.Charts.Ask.ShownLeaver, DRagLint.Charts.ReportHeader.BuildCommandLine, DRagLint.Charts.ReportHeader.TReportCommand.Get, DRagLint.Charts.ReportHeader.TReportCommand.Has, System.SysUtils.ExpandFileName</para>
/// <para>Returns: 'COMMAND ' + BuildCommandLine(Shown)</para>
/// <seealso cref="DRagLint.Charts.Ask.ReportCommandText.Keep"/>
/// <seealso cref="DRagLint.Charts.Ask.ShownLeaver"/>
/// <seealso cref="DRagLint.Charts.ReportHeader.BuildCommandLine"/>
/// <seealso cref="DRagLint.Charts.ReportHeader.TReportCommand.Get"/>
/// <seealso cref="DRagLint.Charts.ReportHeader.TReportCommand.Has"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReportCommandText(const pCmd: TReportCommand): string;

/// <summary>meta.json's regenerate command (New-DiagramArtifact.ps1's $meta.regenerate).</summary>
/// <param name="pArgs">The question, resolved.</param>
/// <returns>'drag-lint ask q --target t --db "db"', then --depth, --cap,
/// --sql-db "s" and --server-db "s" for a question that reads them (even when ''), the
/// counterpart (only when given), --surface-cap, --control and --to, each per the script's lists.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Ask.DrawAnswer (DRagLint.Charts.Ask.pas)</para>
/// <para>Calls: DRagLint.Charts.Ask.InList, DRagLint.Charts.Ask.ReadsCounterpart, DRagLint.Charts.Ask.ShownIndex, DRagLint.Charts.Ask.ShownLeaver, DRagLint.Charts.Question.QuestionReadsServerIndex, DRagLint.Charts.Question.QuestionReadsSqlIndex, DRagLint.Charts.ReportHeader.TReportCommand.Get, DRagLint.Charts.ReportHeader.TReportCommand.Has, System.SysUtils.Format/2, System.SysUtils.IntToStr/1, System.SysUtils.SameText/2</para>
/// <para>Complexity: 18 (cyclomatic, outer body), 30 lines (full implementation)</para>
/// <seealso cref="DRagLint.Charts.Ask.InList"/>
/// <seealso cref="DRagLint.Charts.Ask.ReadsCounterpart"/>
/// <seealso cref="DRagLint.Charts.Ask.ShownIndex"/>
/// <seealso cref="DRagLint.Charts.Ask.ShownLeaver"/>
/// <seealso cref="DRagLint.Charts.Question.QuestionReadsServerIndex"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RegenerateText(const pArgs: TQuestionArgs): string;

/// <summary>The INDEX lines of the answer (Ask-Report's "which index(es) answered").</summary>
/// <param name="pArgs">The question, resolved.</param>
/// <returns>'INDEX &lt;db&gt;', then 'INDEX &lt;server&gt; (server)' and 'INDEX &lt;sql&gt; (sql)' for a
/// question that reads them, then 'INDEX &lt;counterpart&gt; (counterpart)' when given.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Ask.DrawAnswer (DRagLint.Charts.Ask.pas)</para>
/// <para>Calls: DRagLint.Charts.Ask.ReadsCounterpart, DRagLint.Charts.Ask.ShownIndex, DRagLint.Charts.Question.QuestionReadsServerIndex, DRagLint.Charts.Question.QuestionReadsSqlIndex, System.SysUtils.SameText/2</para>
/// <seealso cref="DRagLint.Charts.Ask.ReadsCounterpart"/>
/// <seealso cref="DRagLint.Charts.Ask.ShownIndex"/>
/// <seealso cref="DRagLint.Charts.Question.QuestionReadsServerIndex"/>
/// <seealso cref="DRagLint.Charts.Question.QuestionReadsSqlIndex"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function AnswerIndexLines(const pArgs: TQuestionArgs): TArray<string>;

/// <summary>The result lines Ask-Report reads back from a chart's graph.dot.</summary>
/// <param name="pDotLines">graph.dot, one element per line.</param>
/// <param name="pRegenerate">meta.json's regenerate command (names the cap of a '+N more' line).</param>
/// <param name="pMaxRows">How many result rows to print.</param>
/// <param name="pDotPath">graph.dot's path, for the 'more rows' line.</param>
/// <param name="pShellPath">index.html's path, for the 'no anchored rows' line.</param>
/// <returns>'  TARGET ...' lines, then the result rows, then '  ... &lt;not shown&gt;' lines.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Ask.DrawAnswer (DRagLint.Charts.Ask.pas)</para>
/// <para>Calls: Copy, DRagLint.Charts.Ask.CapHow, DRagLint.Charts.Ask.HtmlDecode, DRagLint.Charts.Ask.Scrub, DRagLint.Charts.Ask.TrimWs, DRagLint.Charts.Ask.UnescapeDataString, DRagLint.Charts.Text.FileNameOf, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Contains, System.Generics.Collections.TList.Create/0 (+6 more)</para>
/// <para>Complexity: 19 (cyclomatic, outer body), 71 lines (full implementation)</para>
/// <seealso cref="DRagLint.Charts.Ask.CapHow"/>
/// <seealso cref="DRagLint.Charts.Ask.HtmlDecode"/>
/// <seealso cref="DRagLint.Charts.Ask.Scrub"/>
/// <seealso cref="DRagLint.Charts.Ask.TrimWs"/>
/// <seealso cref="DRagLint.Charts.Ask.UnescapeDataString"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DotAnswerRows(const pDotLines: TArray<string>; const pRegenerate: string; pMaxRows: Integer;
  const pDotPath, pShellPath: string): TArray<string>;

/// <summary>Decodes HTML character references as System.Net.WebUtility.HtmlDecode does for
/// the text a chart label can hold.</summary>
/// <param name="pText">Text with &amp;amp; &amp;lt; &amp;gt; &amp;quot; &amp;apos; and
/// numeric (&amp;#NNN; / &amp;#xHH;) references.</param>
/// <returns>The decoded text, one pass; any other '&amp;' is kept.</returns>
/// <remarks>
/// Approximation: the other HTML named entities are not decoded. A chart label never
/// holds one -- XmlText escapes every '&amp;' and the emitters add only &amp;#183;.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Ask.DotAnswerRows (DRagLint.Charts.Ask.pas)</para>
/// <para>Calls: Copy, System.StrUtils.PosEx, System.SysUtils.CharInSet/2, System.SysUtils.StrToIntDef, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0, System.SysUtils.TStringHelper.Contains/1</para>
/// <para>Returns: pText; SB.ToString</para>
/// <para>Complexity: 20 (cyclomatic, outer body), 41 lines (full implementation)</para>
/// <seealso cref="System.StrUtils.PosEx"/>
/// <seealso cref="System.SysUtils.CharInSet"/>
/// <seealso cref="System.SysUtils.StrToIntDef"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function HtmlDecode(const pText: string): string;

/// <summary>Decodes %XX escapes as [uri]::UnescapeDataString: bytes as UTF-8, '+' kept.</summary>
/// <param name="pText">Escaped text.</param>
/// <returns>The decoded text; a '%' not followed by two hex digits is kept.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Ask.DotAnswerRows (DRagLint.Charts.Ask.pas)</para>
/// <para>Calls: Byte, DRagLint.Charts.Ask.HexVal, System.SysUtils.TEncoding.GetString/1, System.SysUtils.TEncoding.GetUTF8, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0, System.SysUtils.TStringHelper.Contains/1</para>
/// <para>Returns: pText; SB.ToString</para>
/// <seealso cref="DRagLint.Charts.Ask.HexVal"/>
/// <seealso cref="System.SysUtils.TEncoding.GetString"/>
/// <seealso cref="System.SysUtils.TEncoding.GetUTF8"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
/// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function UnescapeDataString(const pText: string): string;

implementation

uses
  System.SysUtils,
  DRagLint.Charts.CallCond, // dl:unit DRagLint.Charts.CallCond accepted -- CONDITION_NOT_READ is the start of the text OnlyWhen returns, so the row can tell it from a condition
  DRagLint.Core.DirWalk,
  DRagLint.Charts.Dot, // dl:unit DRagLint.Charts.Dot accepted -- DOT_MAX_PATH is the limit of dot.exe itself and stands beside the code that starts it
  DRagLint.Charts.Overload, { 2.8 ASK28 }
  DRagLint.Core.FileTime,
  Winapi.Windows, System.Classes, System.Hash, System.IOUtils, System.StrUtils, System.Character, System.DateUtils,
  System.Generics.Collections, System.Generics.Defaults, System.RegularExpressions, DRagLint.Charts.Text
  , DRagLint.Charts.Index // QualifiedTarget turns a typed name into the qualified one before any question reads it
  , DRagLint.Charts.Picture // the drawing as an image with its links over it
  , DRagLint.Charts.Viewer // dl:unit DRagLint.Charts.Viewer accepted -- the viewer css/js/version consts are one versioned source that HTML_TEMPLATE inlines; Ask reads all three
  , DRagLint.Charts.Facts // dl:unit DRagLint.Charts.Facts accepted -- the facts.json packet of the chart this bundle holds is built from the same graph.dot and viewer nodes written here
  , DRagLint.Charts.Tools // dl:unit DRagLint.Charts.Tools accepted -- the clone-guard override's variable name travels with the guard (CloneDb) that reads it
  ;

const
  LF = #10;
  CRLF = #13#10;
  ROW_INDENT = '  ';
  GRAPH_DOT = 'graph.dot';
  GRAPH_SVG = 'graph.svg';
  GRAPH_PLAIN = 'graph.plain';
  GRAPH_PNG = 'graph.png';
  GRAPH_PDF = 'graph.pdf';
  META_JSON = 'meta.json';
  SHELL_HTML = 'index.html';
  XREF_TXT = 'xref.txt';
  PATH_QUESTION = 'path';
  CROSSES_BOUNDARY = 'crosses-boundary';
  KNOWLEDGE_MAP = 'knowledge-map';
  SENT_NOT_HANDLED = 'sent-not-handled';  { v156 CHB-2: the second question that reads --counterpart-db }
  ARCH_DELTA = 'architecture-delta';  { v156 G47: the third }
  ISO_UTC = 'yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"';
  ASKED_ON = 'yyyy"-"mm"-"dd hh":"nn';
  HEX_BASE = 16;
  HEX_LETTER_BASE = 10;
  MAX_CODE_POINT = $10FFFF;
  SURROGATE_FIRST = $D800;
  SURROGATE_LAST = $DFFF;
  ESCAPE_LEN = 3;
  { Ask-Report's dot read-back }
  RE_FOCUS_OPEN = '^\s*subgraph cluster_focus';
  RE_CLUSTER_CLOSE = '^\s*\}\s*$';
  RE_PLAIN_TD = '<TD(?![^>]*HREF=)[^>]*>(.*?)</TD>';
  RE_ANCHORED_TD = '<TD[^>]*?HREF="draglint://open\?file=([^"&]*)&amp;line=(\d+)"[^>]*?TITLE="([^"]*)"[^>]*>(.*?)</TD>';
  RE_FIRST_FONT = '<FONT[^>]*>(.*?)</FONT>';
  RE_TAG = '<[^>]+>';
  RE_NOT_PRINTABLE = '[^\x20-\x7E]';
  RE_NOT_SHOWN = 'not shown';
  RE_MORE = '^\+\d+ more';
  RE_CAP_ARG = ' --(surface-cap|cap) (\d+)';
  RE_TIP_SEP = '\s--\s';
  RE_TIP_SPLIT = '\s+--\s+';
  RE_WHITESPACE = '\s';
  RE_SLUG = '[^A-Za-z0-9]';
  G_FILE = 1;
  G_LINE = 2;
  G_TIP = 3;
  G_BODY = 4;
  G_INNER = 1;
  G_CAP_NAME = 1;
  G_CAP_VALUE = 2;
  { New-DiagramArtifact's per-question regenerate arguments }
  REGEN_DEPTH: array[0..9] of string = ('butterfly', 'who-calls', 'what-it-calls', 'change-impact',
    'exception-paths', 'round-trip', 'class-diagram', 'value-origin', 'value-use', 'table-relations');
  REGEN_CAP: array[0..30] of string = ('who-writes', 'who-reads', 'hierarchy', 'wiring', 'protocol-trace',
    'shown-where', 'tested-by', 'crosses-boundary', 'exception-paths', 'consumers', 'feeds-from',
    'lands-where', 'path', 'class-diagram', 'sequence', 'control-flow', SENT_NOT_HANDLED, 'dependency-matrix',
    'main-sequence', 'hotspots', 'value-origin', 'value-use', 'change-coupling', 'container-map',
    'field-journey', 'table-relations', 'form-data-map', 'findings-map', 'thread-map', 'datamodule-map', KNOWLEDGE_MAP);

  { The bundle page: New-DiagramArtifact.ps1's index.html grown into viewer v1 (G-77 S1). The style and the script
    are DRagLint.Charts.Viewer's, inlined; the @@NAME@@ tokens are filled by .Replace (the source holds '%', so no
    Format). @@NODES@@ is the node list the recentre reads (meta.json "nodes"). }
  HTML_TEMPLATE =
    '<!doctype html>' + LF +
    '<meta charset="utf-8">' + LF +
    '<meta http-equiv="Content-Security-Policy" content="form-action ''none''; base-uri ''none''">' + LF +
    '<title>@@QUESTION@@ -- @@SHORT@@</title>' + LF +
    '<style>' + LF +
    VIEWER_CSS +
    '</style>' + LF +
    '<nav id="dl-tabs" class="tabs" hidden></nav>' + LF +
    '<header>' + LF +
    '  <h1>@@QUESTION@@ &mdash; <code>@@SHORT@@</code></h1>' + LF +
    '  <div class="meta">' + LF +
    '    <span><b>@@LEFTCOUNT@@</b> @@LEFTLABEL@@</span>' + LF +
    '    <span><b>@@RIGHTCOUNT@@</b> @@RIGHTLABEL@@</span>' + LF +
    '    @@ANCHORSPAN@@' + LF +
    '    <span>index <b>@@INDEXNAME@@</b></span>' + LF +
    '    <span>generated <b>@@GENERATED@@</b></span>' + LF +
    '  </div>' + LF +
    '</header>' + LF +
    '<main>' + LF +
    '  <div class="stage">@@SVG@@</div>' + LF +
    '' + LF +
    '  <details class="notes"><summary>about this chart and its files</summary>' + LF +
    '  <div class="note">' + LF +
    '@@NOTE@@' + LF +
    '  </div>' + LF +
    '  <footer>' + LF +
    '  @@FOOTFILES@@meta.json (regenerate command + index fingerprint)' + LF +
    '  </footer>' + LF +
    '  </details>' + LF +
    '</main>' + LF +
    '<div id="toast"></div>' + LF +
    '<script type="application/json" id="dl-nodes">@@NODES@@</script>' + LF +
    '<script>' + LF +
    VIEWER_JS +
    '</script>';

  { The text branch (round-trip): New-DiagramArtifact.ps1:308-340, verbatim }
  HR_RULE = '<hr style="border:0;border-top:1px solid var(--line);margin:16px 0">';
  PRE_OPEN = '<pre style="margin:0;font:13px/1.5 var(--mono);white-space:pre">';
  PRE_CLOSE = '</pre>';
  ERR_OPEN = '<p class="k"><b>The chart could not be drawn:</b> ';
  ERR_CLOSE = '</p>';
  ANCHOR_SPAN_TEXT = '<span><b>%d</b> of <b>%d</b> @file:line anchors link to the IDE</span>';
  FOOT_FILES_TEXT = 'trace.dlgraph (Form A text) &middot; ';
  TRACE_DLGRAPH = 'trace.dlgraph';
  NOTE_CHART_FAIL = 'NOTE the chart could not be drawn: ';
  RE_TRACE_ANCHOR = '(?<= )@([A-Za-z0-9_$.\-]+\.(?:pas|dfm|dpr|inc|sql)):([1-9]\d*)';
  NOTE_TEXT =
    '    <p><b>The answer is the document; the picture is drawn from it.</b> <code class="k">@@QUESTION@@</code> answers in' + LF +
    '    Form A TEXT (<code class="k">trace.dlgraph</code>; grammar:' + LF +
    '    <code class="k">charts\form-a-grammar-spec.md</code> section 8). Each step''s anchor is' + LF +
    '    written as <code class="k">@File.pas:line</code>; an anchor whose file the indexes name exactly' + LF +
    '    once is a <code class="k">draglint://open?file=..&amp;line=..</code> link that opens the line in' + LF +
    '    your running IDE, through the protocol handler' + LF +
    '    (<code class="k">drag-lint protocol register</code>, once per user). An anchor left' + LF +
    '    as plain text names a file the indexes hold at zero or several paths.</p>' + LF +
    '    <p style="margin-top:10px">The picture above the text is drawn FROM it (no second walk): lanes client, pipe,' + LF +
    '    server, database; a numbered row per step, its WHEN / UNLESS guards under it verbatim; anything not drawn is' + LF +
    '    named in the chart''s Legend. Its rows open the same lines in the IDE.</p>';

  NOTE_CHART =
    '    <p><b>Clicks open the file in your running IDE.</b> Every row is a real anchor' + LF +
    '    carrying <code class="k">draglint://open?file=..&amp;line=..</code>. The IDE' + LF +
    '    plugin already runs the pipe server' + LF +
    '    (<code class="k">DragLint.Plugin.OpenSourceServer.pas</code>, started from' + LF +
    '    <code class="k">DragLint.Plugin.Wizard.pas:117</code>), listening on' + LF +
    '    <code class="k">\\.\pipe\drag-lint-open-source</code> for' + LF +
    '    <code class="k">&lt;file&gt;&lt;TAB&gt;&lt;line&gt;&lt;LF&gt;</code>.</p>' + LF +
    '    <p style="margin-top:10px">A browser cannot write to a named pipe, so the' + LF +
    '    one-time bridge is a protocol handler:' + LF +
    '    <code class="k">drag-lint protocol register</code> (HKCU only,' + LF +
    '    no elevation, <code class="k">drag-lint protocol unregister</code> to undo). A click also shows' + LF +
    '    a short note naming the file and line it asked for; if nothing opens, the' + LF +
    '    handler is not registered on this machine. The handler opens only a local' + LF +
    '    source file (.pas .dfm .dpr .inc .sql .fmx) and, when the IDE is not' + LF +
    '    running, shows it in Notepad.</p>';

  { knowledge-map is a text question too, but no Form A trace }
  NOTE_KNOWLEDGE =
    '    <p><b>The answer is the text; the picture shows the most used units.</b> The picture and facts.json hold no names of' + LF +
    '    people. <code class="k">knowledge_map.html</code> beside this page is the whole map as one page to read and to pass on, and' + LF +
    '    <code class="k">knowledge_map.json</code> the same as data. With --no-names no page holds a full path.</p>';

  ANCHOR_SPAN = '<span><b>%d</b> click targets</span>';
  FOOT_FILES = 'graph.svg &middot; graph.png &middot; graph.pdf &middot; graph.plain (geometry, same layout run) &middot; ';

function InList(const pId: string; const pList: array of string): Boolean;
begin
  for var S in pList do
    if SameText(S, pId) then
      Exit(True);
  Result:= False;
end;

{ String.Trim: Char.IsWhiteSpace at both ends }
function TrimWs(const pS: string): string;
begin
  var B:= 1;
  var E:= Length(pS);
  while (B <= E) and pS[B].IsWhiteSpace do
    Inc(B);
  while (E >= B) and pS[E].IsWhiteSpace do
    Dec(E);
  Result:= Copy(pS, B, E - B + 1);
end;

function BundleSlug(const pTarget: string): string;
begin
  Result:= TRegEx.Replace(pTarget, RE_SLUG, '_');
end;

/// <summary>The bundle folder of one answer.</summary>
/// <param name="pOutRoot">The folder that holds the bundles.</param>
/// <param name="pName">The wanted folder name: the question, '-' and the slug of the target.</param>
/// <returns>pOutRoot\pName. When the files of a chart would not fit into DOT_MAX_PATH there, the start of pName and a hash of the
/// whole name; the same name gives the same folder each time. Not cut when pOutRoot alone is too long: DotRun then says so.</returns>
function BundleFolder(const pOutRoot, pName: string): string;
const
  FILE_ROOM = 28;   { '\', the shortest cut file name (17) and '.try.plain': what FittingBaseName needs below the folder }
  MIN_START = 24;   { characters of the name that stay readable before the hash; the question is part of them }
begin
  Result:= TPath.Combine(pOutRoot, pName);
  var Room:= DOT_MAX_PATH - FILE_ROOM - Length(TPath.Combine(ExpandFileName(pOutRoot), '_')) + 1;
  var Mark:= '_' + THashFNV1a32.GetHashString(pName);
  if (Length(pName) > Room) and (Room - Length(Mark) >= MIN_START) then
    Result:= TPath.Combine(pOutRoot, pName.Substring(0, Room - Length(Mark)) + Mark);
end;

// the last two '.'-segments joined by '_' (New-DiagramArtifact.ps1:109, one end of the path slug)
function LastSegments(const pQ: string): string;
begin
  var Parts:= pQ.Split(['.']);
  Result:= if Length(Parts) > 1 then Parts[High(Parts) - 1] + '_' + Parts[High(Parts)] else pQ;
end;

{ v290 KNOWMAP29: with --no-names the person of --if-leaves is not repeated in the answer; a letter is no name. }
function ShownLeaver(const pCmd: TReportCommand): string;
begin
  Result:= pCmd.Get('IfLeaves');
  if pCmd.Has('NoNames') and not TRegEx.IsMatch(Result, '^A\d+$') then
    Result:= 'the person';
end;

function ReportCommandText(const pCmd: TReportCommand): string;
var
  Shown: TReportCommand;

  procedure Keep(const pName, pValue: string);
  begin
    var A: TCommandArg;
    A.Name:= pName;
    A.Value:= pValue;
    Shown.Args:= Shown.Args + [A];
  end;

begin
  // WHICH arguments the line names is decided here (Get-ReportCommandLine); HOW they are spelled,
  // ordered and quoted is BuildCommandLine's, so every carrier prints one grammar.
  Shown:= Default(TReportCommand);
  Shown.Question:= pCmd.Question;
  Keep('Target', pCmd.Get('Target'));
  if pCmd.Get('To') <> '' then
    Keep('To', pCmd.Get('To'));
  if pCmd.Get('Project') <> '' then
    Keep('Project', ExpandFileName(pCmd.Get('Project')))
  else if pCmd.Get('In') <> '' then
    Keep('In', ExpandFileName(pCmd.Get('In')));
  for var N in ['Depth', 'Cap', 'SurfaceCap', 'MaxRows'] do
    if pCmd.Has(N) then
      Keep(N, pCmd.Get(N));
  for var N in ['Control', 'Mode', 'Since', 'MinSupport', 'CoverageDb'] do
    if pCmd.Get(N) <> '' then
      Keep(N, pCmd.Get(N));
  if pCmd.Get('IfLeaves') <> '' then
    Keep('IfLeaves', ShownLeaver(pCmd));
  if pCmd.Has('NoNames') then
    Keep('NoNames', '');
  Result:= 'COMMAND ' + BuildCommandLine(Shown);
end;

function HtmlDecode(const pText: string): string;
begin
  if not pText.Contains('&') then
    Exit(pText);
  var SB:= TStringBuilder.Create;
  try
    var I:= 1;
    while I <= Length(pText) do
    begin
      var Semi:= if pText[I] = '&' then PosEx(';', pText, I + 1) else 0;
      if Semi > 0 then
      begin
        var Name:= Copy(pText, I + 1, Semi - I - 1);
        var Code:= -1;
        if Name = 'amp' then Code:= Ord('&')
        else if Name = 'lt' then Code:= Ord('<')
        else if Name = 'gt' then Code:= Ord('>')
        else if Name = 'quot' then Code:= Ord('"')
        else if Name = 'apos' then Code:= Ord('''')
        else if (Length(Name) > 1) and (Name[1] = '#') then
        begin
          var Num:= Copy(Name, 2, MaxInt);
          if (Num <> '') and CharInSet(Num[1], ['x', 'X']) then
            Code:= StrToIntDef('$' + Copy(Num, 2, MaxInt), -1)
          else if (Num <> '') and CharInSet(Num[1], ['0'..'9']) then
            Code:= StrToIntDef(Num, -1);
        end;
        if (Code >= 0) and (Code <= MAX_CODE_POINT) and not ((Code >= SURROGATE_FIRST) and (Code <= SURROGATE_LAST)) then  // dl:ok manual-inrange@5245 -- REVIEWED SLZ-S11 2026-11-22: fixer d8ebefa10 declines this shape (mixed with other operands / no System.Math); the explicit bounds read as clearly as InRange
        begin
          SB.Append(Char.ConvertFromUtf32(Code));
          I:= Semi + 1;
          Continue;
        end;
      end;
      SB.Append(pText[I]);
      Inc(I);
    end;
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

function HexVal(const pC: Char): Integer;
begin
  case pC of
    '0'..'9': Result:= Ord(pC) - Ord('0');
    'a'..'f': Result:= Ord(pC) - Ord('a') + HEX_LETTER_BASE;
    'A'..'F': Result:= Ord(pC) - Ord('A') + HEX_LETTER_BASE;
  else
    Result:= -1;
  end;
end;

function UnescapeDataString(const pText: string): string;
var
  Bytes: TBytes;
begin
  if not pText.Contains('%') then
    Exit(pText);
  var SB:= TStringBuilder.Create;
  try
    var I:= 1;
    while I <= Length(pText) do
    begin
      Bytes:= nil;
      while (I + 2 <= Length(pText)) and (pText[I] = '%') and (HexVal(pText[I + 1]) >= 0) and (HexVal(pText[I + 2]) >= 0) do
      begin
        Bytes:= Bytes + [Byte(HexVal(pText[I + 1]) * HEX_BASE + HexVal(pText[I + 2]))];
        Inc(I, ESCAPE_LEN);
      end;
      if Length(Bytes) > 0 then
      begin
        SB.Append(TEncoding.UTF8.GetString(Bytes));
        Continue;
      end;
      SB.Append(pText[I]);
      Inc(I);
    end;
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

function Scrub(const pS: string): string;
begin
  Result:= TRegEx.Replace(pS, RE_NOT_PRINTABLE, ' ');
end;

{ What a '+N more' line says about raising the cap, from the regenerate command }
function CapHow(const pRegenerate: string): string;
begin
  var Cm:= TRegEx.Match(pRegenerate, RE_CAP_ARG);
  if Cm.Success then
  begin
    // the flag as the regenerate command and the COMMAND line spell it: --cap or --surface-cap
    var CapName:= Cm.Groups[G_CAP_NAME].Value;
    Result:= Format(' (--%s %s; raise --%s to see them)', [CapName, Cm.Groups[G_CAP_VALUE].Value, CapName]);
  end
  else
    Result:= ' (raise --cap to see them)';
end;

function DotAnswerRows(const pDotLines: TArray<string>; const pRegenerate: string; pMaxRows: Integer;
  const pDotPath, pShellPath: string): TArray<string>;
begin
  { ordinal Contains, as List[string].Contains: TStringList.IndexOf would compare with AnsiCompareStr }
  var Rows:= TList<string>.Create;
  var Targets:= TList<string>.Create;
  var NotShown:= TList<string>.Create;
  try
    var InFocus:= False;
    for var DL in pDotLines do
    begin
      if TRegEx.IsMatch(DL, RE_FOCUS_OPEN, [roIgnoreCase]) then InFocus:= True
      else if TRegEx.IsMatch(DL, RE_CLUSTER_CLOSE) then InFocus:= False;
      for var M in TRegEx.Matches(DL, RE_PLAIN_TD) do
      begin
        var Txt:= Scrub(TrimWs(HtmlDecode(TRegEx.Replace(M.Groups[G_INNER].Value, RE_TAG, ''))));
        if not TRegEx.IsMatch(Txt, RE_NOT_SHOWN, [roIgnoreCase]) then
          Continue;
        var Shown:= if TRegEx.IsMatch(Txt, RE_MORE, [roIgnoreCase]) then Txt + CapHow(pRegenerate) else Txt;
        if not NotShown.Contains(Shown) then
          NotShown.Add(Shown);
      end;
      for var M in TRegEx.Matches(DL, RE_ANCHORED_TD) do
      begin
        var Tip:= TrimWs(HtmlDecode(M.Groups[G_TIP].Value));
        var Font:= TRegEx.Match(M.Groups[G_BODY].Value, RE_FIRST_FONT);
        var LabelText:= if Font.Success then Font.Groups[G_INNER].Value else '';
        LabelText:= TrimWs(HtmlDecode(TRegEx.Replace(LabelText, RE_TAG, '')));
        var Note:= '';
        var Name: string;
        if TRegEx.IsMatch(Tip, RE_TIP_SEP) then
          Name:= TrimWs(Copy(Tip, 1, TRegEx.Match(Tip, RE_TIP_SPLIT).Index - 1))
        else if (Tip <> '') and not TRegEx.IsMatch(Tip, RE_WHITESPACE) then
          Name:= Tip
        else
        begin
          Name:= LabelText;
          Note:= Tip;
        end;
        var Leaf:= FileNameOf(UnescapeDataString(M.Groups[G_FILE].Value));
        var Line:= StrToIntDef(M.Groups[G_LINE].Value, 0);
        var Row:= if Line > 0 then Format('%s @%s:%s', [Name, Leaf, M.Groups[G_LINE].Value]) else Name + ' @' + Leaf;
        if Note <> '' then
          Row:= Row + ' -- ' + Note;
        Row:= Scrub(Row);
        if InFocus then
        begin
          if not Targets.Contains(Row) then Targets.Add(Row);
        end
        else if not Rows.Contains(Row) then
          Rows.Add(Row);
      end;
    end;
    Result:= [];
    for var T in Targets do
      Result:= Result + [ROW_INDENT + 'TARGET ' + T];
    if Rows.Count = 0 then
      Result:= Result + [ROW_INDENT + '(no anchored result rows -- open ' + pShellPath + ')'];
    for var K:= 0 to Rows.Count - 1 do
      if K < pMaxRows then
        Result:= Result + [ROW_INDENT + Rows[K]];
    for var T in NotShown do
      Result:= Result + [ROW_INDENT + '... ' + T];
    if Rows.Count > pMaxRows then
      Result:= Result + [Format('%s... %d more row(s) not printed here (--max-rows %d): %s',
        [ROW_INDENT, Rows.Count - pMaxRows, pMaxRows, pDotPath])];
  finally
    NotShown.Free;
    Targets.Free;
    Rows.Free;
  end;
end;

{ v156 CHB-2: the questions whose answer read the counterpart index, so the regenerate line and the INDEX
  lines must name it }
function ReadsCounterpart(const pQuestion: string): Boolean;
begin
  Result:= SameText(pQuestion, CROSSES_BOUNDARY) or SameText(pQuestion, SENT_NOT_HANDLED)
    or SameText(pQuestion, ARCH_DELTA);
end;

{ v290 KNOWMAP29: an answer without names is passed on, and a folder can hold a name. An index in the _D-RAG folder of its project is shown
  below the project, any other by its file name. }
function ShownIndex(const pArgs: TQuestionArgs): string;
const
  INDEX_FOLDER = '_D-RAG';
begin
  if not pArgs.Command.Has('NoNames') then
    Exit(pArgs.DbPath);
  Result:= FileNameOf(pArgs.DbPath);
  if SameText(ExtractFileName(ExtractFileDir(pArgs.DbPath)), INDEX_FOLDER) then
    Result:= INDEX_FOLDER + '\' + Result;
end;

function RegenerateText(const pArgs: TQuestionArgs): string;
begin
  Result:= Format('drag-lint ask %s --target %s --db "%s"', [pArgs.Question, pArgs.Target, ShownIndex(pArgs)]);
  if InList(pArgs.Question, REGEN_DEPTH) then
    Result:= Result + ' --depth ' + IntToStr(pArgs.Depth);
  if InList(pArgs.Question, REGEN_CAP) then
    Result:= Result + ' --cap ' + IntToStr(pArgs.Cap);
  if QuestionReadsSqlIndex(pArgs.Question) and not SameText(pArgs.SqlDbPath, pArgs.DbPath) then
    Result:= Result + ' --sql-db "' + pArgs.SqlDbPath + '"';
  if QuestionReadsServerIndex(pArgs.Question) and not SameText(pArgs.ServerDbPath, pArgs.DbPath) then
    Result:= Result + ' --server-db "' + pArgs.ServerDbPath + '"';
  if ReadsCounterpart(pArgs.Question) and (pArgs.CounterpartDb <> '') then
    Result:= Result + ' --counterpart-db "' + pArgs.CounterpartDb + '"';
  if SameText(pArgs.Question, 'class-surface') then
    Result:= Result + ' --surface-cap ' + IntToStr(pArgs.SurfaceCap);
  if SameText(pArgs.Question, 'event-wiring') and (pArgs.Command.Get('Control') <> '') then
    Result:= Result + ' --control ' + pArgs.Command.Get('Control');
  if SameText(pArgs.Question, PATH_QUESTION) then
    Result:= Result + ' --to ' + pArgs.Command.Get('To');
  { v156 G46 }
  if pArgs.Command.Get('Since') <> '' then
    Result:= Result + ' --since ' + pArgs.Command.Get('Since');
  if pArgs.Command.Get('MinSupport') <> '' then
    Result:= Result + ' --min-support ' + pArgs.Command.Get('MinSupport');
  if pArgs.Command.Get('IfLeaves') <> '' then { v290 KNOWMAP29 }
    Result:= Result + ' --if-leaves "' + ShownLeaver(pArgs.Command) + '"';
  if pArgs.Command.Has('NoNames') then
    Result:= Result + ' --no-names';
  if pArgs.Command.Get('CoverageDb') <> '' then { v210 N21 }
    Result:= Result + ' --coverage-db "' + pArgs.Command.Get('CoverageDb') + '"';
end;

{ which index(es) answered (Ask-Report fix round 1, M-1): the project index, then any other the question read }
function AnswerIndexLines(const pArgs: TQuestionArgs): TArray<string>;
begin
  Result:= ['INDEX ' + ShownIndex(pArgs)];
  if QuestionReadsServerIndex(pArgs.Question) and not SameText(pArgs.ServerDbPath, pArgs.DbPath) then
    Result:= Result + ['INDEX ' + pArgs.ServerDbPath + ' (server)'];
  if QuestionReadsSqlIndex(pArgs.Question) and not SameText(pArgs.SqlDbPath, pArgs.DbPath) then
    Result:= Result + ['INDEX ' + pArgs.SqlDbPath + ' (sql)'];
  if ReadsCounterpart(pArgs.Question) and (pArgs.CounterpartDb <> '') then
    Result:= Result + ['INDEX ' + pArgs.CounterpartDb + ' (counterpart)'];
end;

function JsonPair(const pIndent, pName, pJson: string; pLast: Boolean): string;
begin
  Result:= pIndent + PsJsonString(pName) + ': ' + pJson + (if pLast then '' else ',') + CRLF;
end;

function MetaJson(const pArgs: TQuestionArgs; const pChart: TChartResult; const pLeftLabel, pRightLabel,
  pGenerated, pRegenerate, pNodesJson, pFactsText: string): string;
const
  IND = '  ';
  IND2 = '    ';
begin
  var Size:= TFile.GetSize(pArgs.DbPath);  { raises for a missing index, as Get-Item does }
  var Mtime:= FormatDateTime(ISO_UTC, TFile.GetLastWriteTimeUtc(pArgs.DbPath));
  var SB:= TStringBuilder.Create;
  try
    SB.Append('{').Append(CRLF);
    SB.Append(JsonPair(IND, 'viewer', IntToStr(VIEWER_VERSION), False));
    SB.Append(JsonPair(IND, 'nodes', pNodesJson, False));
    SB.Append(JsonPair(IND, 'question', PsJsonString(pArgs.Question), False));
    SB.Append(JsonPair(IND, 'qname', PsJsonString(pArgs.Target), False));
    SB.Append(JsonPair(IND, 'depth', IntToStr(pArgs.Depth), False));
    SB.Append(JsonPair(IND, 'index', PsJsonString(if pArgs.Command.Has('NoNames') then ShownIndex(pArgs) else ExpandFileName(pArgs.DbPath)), False));
    SB.Append(JsonPair(IND, 'indexBytes', IntToStr(Size), False));
    SB.Append(JsonPair(IND, 'indexMtime', PsJsonString(Mtime), False));
    SB.Append(JsonPair(IND, 'generated', PsJsonString(pGenerated), False));
    SB.Append(JsonPair(IND, 'leftLabel', PsJsonString(pLeftLabel), False));
    SB.Append(JsonPair(IND, 'leftCount', if pChart.LeftJson <> '' then pChart.LeftJson else IntToStr(pChart.LeftCount), False));
    SB.Append(JsonPair(IND, 'rightLabel', PsJsonString(pRightLabel), False));
    SB.Append(JsonPair(IND, 'rightCount', if pChart.RightJson <> '' then pChart.RightJson else IntToStr(pChart.RightCount), False));
    SB.Append(JsonPair(IND, 'testChart', 'false', False));
    SB.Append(JsonPair(IND, 'clickTargets', IntToStr(pChart.ClickTargets), False));
    SB.Append(JsonPair(IND, 'allClickable', if pChart.AllClickable then 'true' else 'false', False));
    SB.Append(JsonPair(IND, 'regenerate', PsJsonString(pRegenerate), False));
    SB.Append(JsonPair(IND, 'facts', '{ "file": "' + FACTS_JSON + '", "schema": "' + FACTS_SCHEMA + '", "sha256": "' + FactsSha256(pFactsText) + '" }', False));
    if Length(pChart.Fields) = 0 then
      SB.Append(IND).Append('"emitter": {}').Append(CRLF)
    else
    begin
      SB.Append(IND).Append('"emitter": {').Append(CRLF);
      for var K:= 0 to High(pChart.Fields) do
        SB.Append(JsonPair(IND2, pChart.Fields[K].Name, pChart.Fields[K].Json, K = High(pChart.Fields)));
      SB.Append(IND).Append(if SameText(pArgs.Question, PATH_QUESTION) then '},' else '}').Append(CRLF);
    end;
    { path only: the second routine, a top-level key after the emitter (New-DiagramArtifact.ps1:293) }
    if SameText(pArgs.Question, PATH_QUESTION) then
      SB.Append(JsonPair(IND, 'to', PsJsonString(pArgs.Command.Get('To')), True));
    SB.Append('}').Append(CRLF);
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

function ToCrlf(const pS: string): string;
begin
  Result:= pS.Replace(CRLF, LF).Replace(LF, CRLF);
end;

type
  { Counts and links the anchors of a text question's document: TRegEx.Replace takes a method of object. }
  TAnchorLinker = class
  strict private
    FPaths : TDictionary<string, string>;
    FTotal : Integer;
    FLinked: Integer;
  public
    constructor Create(const pPaths: TArray<TAnchorPath>);
    destructor Destroy; override;
    function Link(const pMatch: TMatch): string;
    property Total: Integer read FTotal;
    property Linked: Integer read FLinked;
  end;

constructor TAnchorLinker.Create(const pPaths: TArray<TAnchorPath>);
begin
  inherited Create;
  FPaths:= TDictionary<string, string>.Create(TIStringComparer.Ordinal);
  for var A in pPaths do
    if not FPaths.ContainsKey(A.Leaf) then
      FPaths.Add(A.Leaf, A.Path);
end;

destructor TAnchorLinker.Destroy;
begin
  FPaths.Free;
  inherited Destroy;
end;

{ A hashtable lookup in the PS: case-insensitive, an empty path is no link. }
function TAnchorLinker.Link(const pMatch: TMatch): string;
begin
  Inc(FTotal);
  var Full: string;
  if not FPaths.TryGetValue(pMatch.Groups[G_FILE].Value, Full) or (Full = '') then
    Exit(pMatch.Value);
  Inc(FLinked);
  Result:= '<a href="' + RowHref(Full, StrToInt(pMatch.Groups[G_LINE].Value)) + '">' + pMatch.Value + '</a>';
end;

{ The <pre> of a text question's document: escaped, each ` @leaf.ext:N` whose leaf pChart.AnchorPaths names a link.
  pTotal / pLinked count the anchors. }
function TraceBody(const pChart: TChartResult; const pTracePath: string; out pTotal, pLinked: Integer): string;
begin
  var Linker:= TAnchorLinker.Create(pChart.AnchorPaths);
  try
    var Esc:= TFile.ReadAllText(pTracePath, TEncoding.UTF8).Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;');
    Esc:= TRegEx.Replace(Esc, RE_TRACE_ANCHOR, Linker.Link, [roIgnoreCase]);
    pTotal:= Linker.Total;
    pLinked:= Linker.Linked;
    Result:= PRE_OPEN + Esc + PRE_CLOSE;
  finally
    Linker.Free;
  end;
end;

{ The shell of a TEXT question (New-DiagramArtifact.ps1:301-340): the chart above the document when graph.svg exists,
  else the reason it was not drawn above it, else the document alone. }
function TextShellHtml(const pArgs: TQuestionArgs; const pChart: TChartResult; const pLeftLabel, pRightLabel,
  pGenerated, pSvgPath, pNodesJson: string): string;
begin
  var Total, Linked: Integer;
  var Pre:= TraceBody(pChart, TPath.Combine(ExtractFilePath(pSvgPath), TRACE_DLGRAPH), Total, Linked);
  var Body:= Pre;
  var FootFiles:= FOOT_FILES_TEXT;
  if TFile.Exists(pSvgPath) then
  begin
    Body:= LinkedPicture(TFile.ReadAllText(pSvgPath, TEncoding.UTF8)) + HR_RULE + Pre;
    FootFiles:= FOOT_FILES + FOOT_FILES_TEXT;
  end
  else if pChart.ChartError <> '' then
    Body:= ERR_OPEN + pChart.ChartError.Replace('&', '&amp;').Replace('<', '&lt;') + ERR_CLOSE + Pre;
  Result:= HTML_TEMPLATE
    .Replace('@@QUESTION@@', pArgs.Question)
    .Replace('@@SHORT@@', pArgs.Target)
    .Replace('@@LEFTCOUNT@@', IntToStr(pChart.LeftCount))
    .Replace('@@LEFTLABEL@@', pLeftLabel)
    .Replace('@@RIGHTCOUNT@@', IntToStr(pChart.RightCount))
    .Replace('@@RIGHTLABEL@@', pRightLabel)
    .Replace('@@ANCHORSPAN@@', Format(ANCHOR_SPAN_TEXT, [Linked, Total]))
    .Replace('@@INDEXNAME@@', FileNameOf(pArgs.DbPath))
    .Replace('@@GENERATED@@', pGenerated)
    .Replace('@@FOOTFILES@@', FootFiles)
    .Replace('@@NODES@@', pNodesJson)
    .Replace('@@NOTE@@', if SameText(pArgs.Question, KNOWLEDGE_MAP) then NOTE_KNOWLEDGE else NOTE_TEXT.Replace('@@QUESTION@@', pArgs.Question))
    .Replace('@@SVG@@', Body);
  Result:= ToCrlf(Result);
end;

function HtmlText(const pText: string): string;
begin
  Result:= pText.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;');
end;

{ pAnswer: the lines of the text answer, shown when there is no picture. }
function ShellHtml(const pArgs: TQuestionArgs; const pChart: TChartResult; const pLeftLabel, pRightLabel,
  pGenerated, pSvgPath, pNodesJson: string; const pAnswer: TArray<string>): string;
begin
  if pChart.TracePath <> '' then
    Exit(TextShellHtml(pArgs, pChart, pLeftLabel, pRightLabel, pGenerated, pSvgPath, pNodesJson));
  var Svg:= if TFile.Exists(pSvgPath) then LinkedPicture(TFile.ReadAllText(pSvgPath, TEncoding.UTF8))
    else ERR_OPEN + HtmlText(pChart.ChartError) + ERR_CLOSE + PRE_OPEN + HtmlText(string.Join(CRLF, pAnswer)) + PRE_CLOSE;
  var Short:= if SameText(pArgs.Question, PATH_QUESTION) then pArgs.Target + ' -&gt; ' + pArgs.Command.Get('To') else pArgs.Target;
  Result:= HTML_TEMPLATE
    .Replace('@@QUESTION@@', pArgs.Question)
    .Replace('@@SHORT@@', Short)
    .Replace('@@LEFTCOUNT@@', IntToStr(pChart.LeftCount))
    .Replace('@@LEFTLABEL@@', pLeftLabel)
    .Replace('@@RIGHTCOUNT@@', IntToStr(pChart.RightCount))
    .Replace('@@RIGHTLABEL@@', pRightLabel)
    .Replace('@@ANCHORSPAN@@', Format(ANCHOR_SPAN, [pChart.ClickTargets]))
    .Replace('@@INDEXNAME@@', FileNameOf(pArgs.DbPath))
    .Replace('@@GENERATED@@', pGenerated)
    .Replace('@@FOOTFILES@@', FOOT_FILES)
    .Replace('@@NODES@@', pNodesJson)
    .Replace('@@NOTE@@', NOTE_CHART)
    .Replace('@@SVG@@', Svg);
  Result:= ToCrlf(Result);
end;

function XrefText(const pArgs: TQuestionArgs; const pShellPath, pGenerated, pRegenerate: string): string;
begin
  var Diagram:= pArgs.Question + ' of ' + pArgs.Target;
  if SameText(pArgs.Question, PATH_QUESTION) then
    Diagram:= Diagram + ' to ' + pArgs.Command.Get('To');
  Result:= '/// <remarks>' + CRLF +
    '/// Diagram: ' + Diagram + CRLF +
    '/// Artifact: ' + (if pArgs.Command.Has('NoNames') then ExtractFileName(pShellPath) else pShellPath) + CRLF +
    '/// Generated: ' + pGenerated + ' from ' + FileNameOf(pArgs.DbPath) + CRLF +
    '/// Regenerate: ' + pRegenerate + CRLF +
    '/// The artifact is REGENERATED, not edited. This comment names a stable path' + CRLF +
    '/// so it never needs rewriting when the diagram changes.' + CRLF +
    '/// </remarks>';
end;

{ Move-Item -Force: one replacing move, the OS error raised as is }
procedure MoveOver(const pFrom, pTo: string);
begin
  if (pFrom = '') or not TFile.Exists(pFrom) then
    Exit;
  if not MoveFileEx(PChar(pFrom), PChar(pTo), MOVEFILE_REPLACE_EXISTING or MOVEFILE_COPY_ALLOWED) then
    RaiseLastOSError;
end;

function IsEmptyDir(const pDir: string): Boolean;
begin
  Result:= Length(TDirectory.GetFileSystemEntries(pDir)) = 0;
end;

{ Runs pWork with the clone-guard override Ask-Report sets around the bundler, when pAllow says so,
  restoring the variable exactly (absent stays absent). }
procedure WithLiveDb(pAllow: Boolean; const pWork: TProc);
begin
  if not pAllow then
  begin
    pWork();
    Exit;
  end;
  var Had:= GetEnvironmentVariable(ALLOW_LIVE_DB_ENV_VAR) <> '';
  var Prev:= GetEnvironmentVariable(ALLOW_LIVE_DB_ENV_VAR);
  Winapi.Windows.SetEnvironmentVariable(PChar(ALLOW_LIVE_DB_ENV_VAR), PChar('1'));
  try
    pWork();
  finally
    if Had then
      Winapi.Windows.SetEnvironmentVariable(PChar(ALLOW_LIVE_DB_ENV_VAR), PChar(Prev))
    else
      Winapi.Windows.SetEnvironmentVariable(PChar(ALLOW_LIVE_DB_ENV_VAR), nil);
  end;
end;

{ facts.json: the dl-chart-facts/2 packet of the chart this bundle holds (owner Q8: in EVERY bundle). Built from the
  graph.dot just written, so the picture and the packet cannot drift; deterministic, ASCII, no absolute path. }
function WriteFacts(const pArgs: TQuestionArgs; const pChart: TChartResult; const pDir: string; const pNodes: TArray<TViewerNode>): string;
begin
  var FactsIn:= Default(TFactsInput);
  FactsIn.Question:= pArgs.Question;
  FactsIn.Target:= pArgs.Target;
  FactsIn.EngineVersion:= pArgs.EngineVersion;
  FactsIn.Fingerprint:= IndexFingerprint(pArgs.DbPath);
  FactsIn.Depth:= pArgs.Depth;
  FactsIn.Cap:= pArgs.Cap;
  FactsIn.Nodes:= pNodes;
  FactsIn.ListsEvents:= pChart.ListsEvents;
  FactsIn.Events:= pChart.Events;
  FactsIn.EventsNote:= pChart.EventsNote;
  FactsIn.EventsAnchor:= pChart.EventsAnchor;
  FactsIn.DbPath:= pArgs.DbPath;
  FactsIn.MaxBytes:= StrToIntDef(pArgs.Command.Get('FactsMaxBytes'), 0);
  var Proj:= pArgs.Command.Get('Project');
  var InArg:= pArgs.Command.Get('In');
  if Proj <> '' then
    FactsIn.ProjectDir:= ExtractFileDir(ExpandFileName(Proj))
  else if InArg <> '' then
    FactsIn.ProjectDir:= if TDirectory.Exists(InArg) then ExpandFileName(InArg) else ExtractFileDir(ExpandFileName(InArg));
  var DotPath:= TPath.Combine(pDir, GRAPH_DOT);
  if TFile.Exists(DotPath) then
    FactsIn.DotText:= TFile.ReadAllText(DotPath, TEncoding.UTF8);
  Result:= BuildFactsJson(FactsIn);
  TFile.WriteAllBytes(TPath.Combine(pDir, FACTS_JSON), TEncoding.ASCII.GetBytes(Result));
end;

{ The questions that look their routine or form up by its qualified name; the others find a bare name themselves. }
function QualifiedKinds(const pQuestion: string): TArray<string>;
begin
  Result:= nil;
  if MatchText(pQuestion, ['butterfly', 'who-calls', 'what-it-calls', PATH_QUESTION, 'touches-tables']) then
    Result:= ['method', 'procedure', 'function', 'constructor', 'destructor']
  else if SameText(pQuestion, 'event-wiring') then
    Result:= ['class'];
end;

{ 2.8 ASK28: the name is qualified; an overload selector after it stays as typed. }
function QualifiedOne(pIndex: TChartsIndex; const pTyped: string; const pKinds: TArray<string>; pSelectable: Boolean): string;
begin
  if not pSelectable then Exit(pIndex.QualifiedTarget(pTyped, pKinds));
  var Name, Selector: string;
  SplitOverloadSelector(pTyped, Name, Selector);
  Result:= pIndex.QualifiedTarget(Name, pKinds) + Selector;
end;

{ pArgs with the target (and the far end of a path) spelled as its qualified name, so the bundle, its command line and the chart
  name one symbol. Raises EChartsIndex with the candidates when a name fits several. }
function WithQualifiedTargets(const pArgs: TQuestionArgs): TQuestionArgs;
begin
  Result:= pArgs;
  var Kinds:= QualifiedKinds(pArgs.Question);
  if Kinds = nil then
    Exit;
  var Selectable:= MatchText(pArgs.Question, ['who-calls', 'what-it-calls', PATH_QUESTION]);
  var Index:= TChartsIndex.Create(pArgs.GuardedDb);
  try
    Result.Target:= QualifiedOne(Index, pArgs.Target, Kinds, Selectable);
    Result.Command.Args:= Copy(pArgs.Command.Args);
    for var K:= 0 to High(Result.Command.Args) do
      if SameText(Result.Command.Args[K].Name, 'Target') then
        Result.Command.Args[K].Value:= Result.Target
      else if SameText(Result.Command.Args[K].Name, 'To') and (Trim(Result.Command.Args[K].Value) <> '') then
        Result.Command.Args[K].Value:= QualifiedOne(Index, Result.Command.Args[K].Value, Kinds, Selectable);
  finally
    Index.Free;
  end;
end;

{ One answer for arguments whose target is final. }
function DrawAnswer(const pArgs: TQuestionArgs; const pEmitter: TChartEmitter): TAskAnswer;
var
  Chart  : TChartResult;
  LeftLabel, RightLabel: string;
begin
  QuestionVocab(pArgs.Question, LeftLabel, RightLabel);
  { New-DiagramArtifact's slug: the target, then '.<Control>' when one is given; path names TWO routines, so its slug
    is the last two segments of each (Class_Method__Class_Method) }
  var Slugged:= if pArgs.Command.Get('Control') <> '' then pArgs.Target + '.' + pArgs.Command.Get('Control') else pArgs.Target;
  if SameText(pArgs.Question, PATH_QUESTION) then
    Slugged:= LastSegments(pArgs.Target) + '__' + LastSegments(pArgs.Command.Get('To'));
  var Dir:= BundleFolder(pArgs.OutRoot, pArgs.Question + '-' + BundleSlug(Slugged));
  var DirWasNew:= not TDirectory.Exists(Dir);
  TryCreateFolder(Dir);
  try
    WithLiveDb(pArgs.AllowLiveDb,
      procedure
      begin
        Chart:= pEmitter(pArgs, Dir);
      end);
  except
    if DirWasNew and TDirectory.Exists(Dir) and IsEmptyDir(Dir) then
      TDirectory.Delete(Dir);
    raise;
  end;
  if Chart.LeftLabel <> '' then
    LeftLabel:= Chart.LeftLabel;
  if Chart.RightLabel <> '' then
    RightLabel:= Chart.RightLabel;
  if (Chart.Layout.Dot <> '') and (Chart.Layout.Svg = '') and (Chart.ChartError = '') then
  begin
    Chart.ChartError:= pArgs.DotMissing;
    { the pictures of an earlier answer in this folder }
    for var Old in [GRAPH_SVG, GRAPH_PLAIN, GRAPH_PNG, GRAPH_PDF] do
      if TFile.Exists(TPath.Combine(Dir, Old)) then
        TFile.Delete(TPath.Combine(Dir, Old)); // an old picture of our own; a wrong 'not there' only leaves it
  end;
  MoveOver(Chart.Layout.Svg, TPath.Combine(Dir, GRAPH_SVG));
  MoveOver(Chart.Layout.Plain, TPath.Combine(Dir, GRAPH_PLAIN));
  MoveOver(Chart.Layout.Dot, TPath.Combine(Dir, GRAPH_DOT));
  MoveOver(Chart.Layout.Png, TPath.Combine(Dir, GRAPH_PNG));
  MoveOver(Chart.Layout.Pdf, TPath.Combine(Dir, GRAPH_PDF));
  var IsText:= Chart.TracePath <> '';
  MoveOver(Chart.TracePath, TPath.Combine(Dir, TRACE_DLGRAPH));

  var Generated:= FormatDateTime(ISO_UTC, NowUtc);
  var Regenerate:= RegenerateText(pArgs);
  var SvgPath:= TPath.Combine(Dir, GRAPH_SVG);
  var Nodes:= if TFile.Exists(SvgPath) then SvgLinkNodes(TFile.ReadAllText(SvgPath, TEncoding.UTF8)) else nil;
  { the index the emitter read: GuardedDb returns this same path once the emitter accepted it }
  ResolveViewerNodes(Nodes, pArgs.DbPath, pArgs.Question, pArgs.Target);
  var FactsText:= WriteFacts(pArgs, Chart, Dir, Nodes);
  TFile.WriteAllText(TPath.Combine(Dir, META_JSON), MetaJson(pArgs, Chart, LeftLabel, RightLabel, Generated, Regenerate,
    ViewerNodesJson(Nodes, '    ', CRLF), FactsText),
    TEncoding.ASCII);
  if not IsText and not TFile.Exists(SvgPath) and (Chart.ChartError = '') then
    raise EChartsQuestion.CreateFmt('%s drew no chart: %s is missing', [pArgs.Question, SvgPath]);
  var ShellPath:= ExpandFileName(TPath.Combine(Dir, SHELL_HTML));
  var Rows: TArray<string>:= [];
  if not IsText then
  begin
    var DotPath:= TPath.Combine(Dir, GRAPH_DOT);
    if TFile.Exists(DotPath) then
      Rows:= TFile.ReadAllLines(DotPath, TEncoding.UTF8);
    Rows:= DotAnswerRows(Rows, Regenerate, pArgs.MaxRows, DotPath, ShellPath);
  end;
  TFile.WriteAllBytes(ShellPath, TEncoding.UTF8.GetBytes(ShellHtml(pArgs, Chart, LeftLabel, RightLabel, Generated, SvgPath,
    ViewerNodesJson(Nodes, '', LF), Rows)));
  TFile.WriteAllBytes(TPath.Combine(Dir, XREF_TXT), TEncoding.ASCII.GetBytes(XrefText(pArgs, ShellPath, Generated, Regenerate)));

  var ToRoutine:= pArgs.Command.Get('To');
  var SentTarget:= if ToRoutine <> '' then pArgs.Target + ' -> ' + ToRoutine else pArgs.Target;
  var Lines: TArray<string>:= [
    Format('%s (drag-lint report %s) for %s, asked on %s, engine %s.', [QuestionPhrase(pArgs.Question), pArgs.Question,
      SentTarget, FormatDateTime(ASKED_ON, pArgs.AskedOn), pArgs.EngineVersion]),
    ReportCommandText(pArgs.Command),
    'BUNDLE ' + (if pArgs.Command.Has('NoNames') then ExtractFileName(ExcludeTrailingPathDelimiter(Dir)) + ' (in the folder of --out-root; default: drag-lint-reports in the temp folder)' else Dir)] + AnswerIndexLines(pArgs);
  if IsText then
  begin
    { Ask-Report.ps1:350-354: the document's lines, then the reason the chart is missing }
    Lines:= Lines + TFile.ReadAllText(TPath.Combine(Dir, TRACE_DLGRAPH), TEncoding.UTF8).TrimRight([#13, #10]).Split([CRLF]);
    if Chart.ChartError <> '' then
      Lines:= Lines + [NOTE_CHART_FAIL + Chart.ChartError];
    Result.Lines:= Lines;
    Result.BundleDir:= Dir;
    Exit;
  end;
  if Chart.Warning <> '' then
    Lines:= Lines + ['NOTE ' + Chart.Warning];
  Lines:= Lines + [Format('CHART %s %s -- %d %s / %d %s', [pArgs.Question, SentTarget, Chart.LeftCount, LeftLabel, Chart.RightCount, RightLabel])];
  if Chart.ChartError <> '' then
    Rows:= Rows + [NOTE_CHART_FAIL + Chart.ChartError];
  for var C in Chart.Conditions do
    Rows:= Rows + [if C.Contains(CONDITION_NOT_READ) then '  ' + C else '  CONDITIONAL ' + C];
  Result.Lines:= Lines + Rows;
  Result.BundleDir:= Dir;
end;

function AskChartQuestion(const pArgs: TQuestionArgs): TAskAnswer;
var
  Emitter: TChartEmitter;
  Final  : TQuestionArgs;
begin
  if not FindChartQuestion(pArgs.Question, Emitter) then
    raise EChartsQuestion.CreateFmt('%s is not ported to Delphi', [pArgs.Question]);
  WithLiveDb(pArgs.AllowLiveDb,
    procedure
    begin
      Final:= WithQualifiedTargets(pArgs);
    end);
  Result:= DrawAnswer(Final, Emitter);
end;

end.
