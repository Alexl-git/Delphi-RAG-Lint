unit DRagLint.CLI.Coverage;

{ drag-lint 1.56 -- lane G51 (gap G-51): the `import-coverage` verb and the coverage store `ask risk` reads.
  Reads a Delphi code-coverage report and keeps, per file and routine, how many lines ran.
  Formats (detected from the content, no flag); both are text XML:
    delphicodecoverage  the report of DelphiCodeCoverage's -xml switch: <srcfile name=".."> / <class name="..">
               / <method name=".."> with <coverage type="line, %" value="75% (3/4)"/> (the "(covered/total)" part
               is the data; a "line" figure wins over "block", which wins over "method"). Its -emma switches
               write binary files; this unit does not read them.
    cobertura  <class filename=".." name=".."> / <method name=".."> with <line number=".." hits=".."/> children
               (one line = one unit; hits > 0 = covered).
  STORAGE (decision, lane G51): a sidecar file <db>.coverage.json beside the index, NOT a table. Every table
  of the index is created by Storage.Schema and a new one is a SCHEMA_VERSION bump (it would re-open every
  library index); the history file of `metrics` (<db>.metrics.jsonl) is the precedent for derived data that
  is not part of the index. The index is opened read-only and never written. A re-import replaces the file.
  Matching (checked against reports of DelphiCodeCoverage 1.0.15): a record is matched only when exactly one
  indexed routine can be meant.
    TFoo.Bar                        the method Unit.TFoo.Bar
    Foo.Foo                         the plain routine Foo, a nested routine Foo, or a method Foo of a class Foo
    TBox<System.Integer>.Get        one instance of the generic method TBox.Get; the unit stands before it in braces
    TFoo.Create@ / TFoo.Destroy@    a class constructor / class destructor
  The report adds up the lines of every routine that shares a name (overloads, nested routines of one name), so a
  name that two indexed routines have is "unknown", as are anonymous methods, operators and the start and finish
  code of a unit: the index has the code, but not under one certain name. Nothing is dropped: the unknown records,
  the records that match no routine and the files that match no indexed file are listed, and the indexed routines
  without a record are counted. }
interface

uses
  DRagLint.Query.Metrics;

type
  /// <summary>One routine record of a coverage report.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.Coverage.pas), DRagLint.CLI.Coverage.FinishMethod (DRagLint.CLI.Coverage.pas), DRagLint.CLI.Coverage.LoadCoverageSidecar (DRagLint.CLI.Coverage.pas), DRagLint.CLI.Coverage.TCoverageMatcher.Candidates (DRagLint.CLI.Coverage.pas), DRagLint.CLI.Coverage.TCoverageMatcher.FileKeyOf (DRagLint.CLI.Coverage.pas) (+2 more)</para>
  /// <para>Used in units: DRagLint.CLI.Coverage</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCoverageRoutine = record
    /// <summary>The source file as the report writes it (base name or path).</summary>
    FileName: string;
    /// <summary>Class.Method, or the unit-qualified routine name.</summary>
    Name: string;
    /// <summary>Lines that ran.</summary>
    Covered: Integer;
    /// <summary>Lines counted; always greater than 0 in a stored record.</summary>
    Total: Integer;
  end;

  /// <summary>A run of consecutive source lines that all ran, or all did not run.</summary>
  TCoverageRange = record
    /// <summary>First line of the run.</summary>
    First: Integer;
    /// <summary>Last line of the run; equal to First for one line.</summary>
    Last: Integer;
    /// <summary>True when the lines ran at least once.</summary>
    Covered: Boolean;
  end;

  /// <summary>The line hits of one source file.</summary>
  /// <remarks>Only lines the report counts are present. A line that the report does not name (a comment, a declaration) ends a range, so a gap is never counted.</remarks>
  TCoverageFile = record
    /// <summary>The source file as the report writes it.</summary>
    FileName: string;
    /// <summary>Sorted, not overlapping, folded: two neighbours differ in Covered or leave a gap.</summary>
    Ranges: TArray<TCoverageRange>;
  end;

  /// <summary>A parsed coverage report.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Charts.Q.Risk.Emit (DRagLint.Charts.Q.Risk.pas) ?, DRagLint.CLI.Coverage.LoadCoverageSidecar (DRagLint.CLI.Coverage.pas), DRagLint.CLI.Coverage.MergeReports (DRagLint.CLI.Coverage.pas), DRagLint.CLI.Coverage.ParseCoverageReport (DRagLint.CLI.Coverage.pas), DRagLint.CLI.CoverageVerb.Gather (DRagLint.CLI.CoverageVerb.pas) (+19 more)</para>
  /// <para>Used in units: DRagLint.Charts.Q.Risk, DRagLint.Charts.TestShow, DRagLint.CLI.Coverage, DRagLint.CLI.CoverageVerb, DRagLint.CLI.PrReport, DRagLint.CLI.TeamExport, DRagLint.Explorer.Overlay, DRagLint.Report.RepairOrder</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCoverageData = record
    /// <summary>The report file that was imported.</summary>
    Source: string;
    /// <summary>'delphicodecoverage' ('emma' in a sidecar written before 2.1) or 'cobertura'.</summary>
    Format: string;
    Routines: TArray<TCoverageRoutine>;
    /// <summary>Line hits per source file; empty when the report carries none (no -xmllines, or a sidecar of schema 1): "no line data".</summary>
    Files: TArray<TCoverageFile>;
    /// <summary>The write time of the report; of the oldest one when several were merged. 0 = not known (a sidecar of schema 1).</summary>
    ReportTime: TDateTime;
    /// <summary>The write time of the index when the report was imported. 0 = not known.</summary>
    IndexTime: TDateTime;
  end;

  /// <summary>An indexed routine and the coverage record matched to it.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.Coverage.pas), DRagLint.CLI.Coverage.TakeRecord (DRagLint.CLI.Coverage.pas)</para>
  /// <para>Used in units: DRagLint.CLI.Coverage</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRoutineCoverage = record
    /// <summary>The metrics row of the routine.</summary>
    Row: TMetricRow;
    /// <summary>True when a coverage record matched.</summary>
    HasData: Boolean;
    Covered: Integer;
    Total: Integer;
  end;

  /// <summary>The result of matching a report against an index.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.Coverage.pas) ?, DRagLint.CLI.Coverage.MatchCoverage (DRagLint.CLI.Coverage.pas), DRagLint.CLI.Coverage.WriteSummary (DRagLint.CLI.Coverage.pas) ?</para>
  /// <para>Used in units: DRagLint.CLI.Coverage</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCoverageMatch = record
    /// <summary>Every indexed routine, in the order given, with its record when one matched.</summary>
    Routines: TArray<TRoutineCoverage>;
    /// <summary>Report records whose routine is not in the index, as "file: name".</summary>
    UnmatchedRoutines: TArray<string>;
    /// <summary>Report records that cannot be given to one routine with certainty, as "file: name (reason)".</summary>
    UnknownRoutines: TArray<string>;
    /// <summary>Report files that match no indexed file (distinct, as the report writes them).</summary>
    UnmatchedFiles: TArray<string>;
    /// <summary>How many report records matched a routine. MatchedCount + UnmatchedRoutines + UnknownRoutines = all records.</summary>
    MatchedCount: Integer;
    /// <summary>How many indexed routines have a record; less than MatchedCount when a generic method was reported per instance.</summary>
    MatchedRoutineCount: Integer;
  end;

/// <summary>Runs the `import-coverage` verb from the process command line (ParamStr(2) onwards).</summary>
/// <returns>0 = imported (unmatched records are reported, not an error); 1 = the sidecar could not be
/// written; 2 = usage error or refusal (no --in / --db, a missing file, an unreadable index, a report
/// with no routine records); 3 = an unknown flag.</returns>
/// <remarks>
/// Writes only <db>.coverage.json. The summary goes to stdout (text, or one JSON document with --json). A report in
/// which no line ran is imported, with a warning (stderr, or the JSON field "warning").
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
/// <para>Calls: DRagLint.CLI.Coverage.Execute, DRagLint.CLI.Coverage.ParseArgs, DRagLint.CLI.Coverage.Usage, DRagLint.Core.CliError.WriteUnknownOption, DRagLint.Core.CmdArgs.ParamCount, DRagLint.Core.CmdArgs.ParamStr, System.SysUtils.FileExists, Writeln</para>
/// <para>Returns: CExitUnknownFlag; Usage(Err); CExitOk; Usage('give --in &lt;report.xml&gt;'); Usage('give --db &lt;file.sqlite&gt;'); if Missing &lt;&gt; '' then Usage('report not found: ' + Missing)</para>
/// <para>Complexity: 10 (cyclomatic, outer body), 35 lines (full implementation)</para>
/// <seealso cref="DRagLint.CLI.Coverage.Execute"/>
/// <seealso cref="DRagLint.CLI.Coverage.ParseArgs"/>
/// <seealso cref="DRagLint.CLI.Coverage.Usage"/>
/// <seealso cref="DRagLint.Core.CliError.WriteUnknownOption"/>
/// <seealso cref="DRagLint.Core.CmdArgs.ParamCount"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunCoverageVerb: Integer;

/// <summary>The file import-coverage writes for an index.</summary>
/// <param name="pDbPath">The index file.</param>
/// <returns>The path beside the index; the file need not exist.</returns>
function CoverageSidecarPath(const pDbPath: string): string;

/// <summary>Reads the sidecar of an index.</summary>
/// <param name="pDbPath">The index file.</param>
/// <param name="pData">The stored records on success.</param>
/// <returns>False when there is no sidecar or it is neither a coverage/1 nor a coverage/2 document. A coverage/1 document
/// reads with no line data (Files is empty).</returns>
/// <exception cref="EJSONParseException"><!-- drag-lint:auto exc -->via System.JSON.TJSONValue.ParseJSONValue</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Q.Risk.Emit (DRagLint.Charts.Q.Risk.pas), DRagLint.Charts.TestShow.RoutineCoverageText (DRagLint.Charts.TestShow.pas), DRagLint.CLI.CoverageVerb.Gather (DRagLint.CLI.CoverageVerb.pas), DRagLint.CLI.PrReport.MeasureNewCoverage (DRagLint.CLI.PrReport.pas), DRagLint.CLI.TeamExport.BundleCoverage (DRagLint.CLI.TeamExport.pas) (+2 more)</para>
/// <para>Calls: Default, DRagLint.CLI.Coverage.CoverageSidecarPath, DRagLint.CLI.Coverage.ReadSidecarLines, DRagLint.Core.Encoding.TSourceFile.ReadAllText/2, System.JSON.TJSONArray.GetEnumerator, System.JSON.TJSONArray.TEnumerator.GetCurrent, System.JSON.TJSONArray.TEnumerator.MoveNext, System.JSON.TJSONObject.GetValue, System.JSON.TJSONValue.GetValue/2, System.JSON.TJSONValue.ParseJSONValue/3, System.SysUtils.FileExists, System.SysUtils.TEncoding.GetUTF8</para>
/// <para>Returns: False; True</para>
/// <para>Mutates: pData (out)</para>
/// <seealso cref="DRagLint.CLI.Coverage.CoverageSidecarPath"/>
/// <seealso cref="DRagLint.CLI.Coverage.ReadSidecarLines"/>
/// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllText"/>
/// <seealso cref="System.JSON.TJSONArray.GetEnumerator"/>
/// <seealso cref="System.JSON.TJSONArray.TEnumerator.GetCurrent"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LoadCoverageSidecar(const pDbPath: string; out pData: TCoverageData): Boolean;

/// <summary>Matches report records to indexed routines.</summary>
/// <param name="pRoutines">The routine rows of the index (LoadMetrics).</param>
/// <param name="pIndexedFiles">The file paths of the index, for the unmatched-file list.</param>
/// <param name="pData">The report.</param>
/// <returns>One entry per routine plus the lists of what did not match; no record is dropped.</returns>
/// <remarks>
/// A record is used at most once. A name that more than one routine has is unknown, never given to the first one. When
/// several records match one routine (the instances of a generic), the routine keeps the record with the largest
/// covered share: at least that many of its lines ran.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Q.Risk.Emit (DRagLint.Charts.Q.Risk.pas), DRagLint.CLI.Coverage.Execute (DRagLint.CLI.Coverage.pas), DRagLint.CLI.CoverageVerb.RoutineItems (DRagLint.CLI.CoverageVerb.pas), DRagLint.Explorer.Overlay.AddCoverage (DRagLint.Explorer.Overlay.pas), DRagLint.Report.RepairOrder.TRepairOrderBuilder.LoadTests (DRagLint.Report.RepairOrder.pas)</para>
/// <para>Calls: Default, DRagLint.CLI.Coverage.BaseKey, DRagLint.CLI.Coverage.FilesNotIn, DRagLint.CLI.Coverage.NamelessReason, DRagLint.CLI.Coverage.TakeRecord, DRagLint.CLI.Coverage.TCoverageMatcher.Candidates, DRagLint.CLI.Coverage.TCoverageMatcher.Create, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.Create/0, System.SysUtils.Format/2</para>
/// <para>Returns: Default(TCoverageMatch)</para>
/// <seealso cref="DRagLint.CLI.Coverage.BaseKey"/>
/// <seealso cref="DRagLint.CLI.Coverage.FilesNotIn"/>
/// <seealso cref="DRagLint.CLI.Coverage.NamelessReason"/>
/// <seealso cref="DRagLint.CLI.Coverage.TakeRecord"/>
/// <seealso cref="DRagLint.CLI.Coverage.TCoverageMatcher.Candidates"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function MatchCoverage(const pRoutines: TArray<TMetricRow>; const pIndexedFiles: TArray<string>;
  const pData: TCoverageData): TCoverageMatch;

/// <summary>Lists the files whose coverage is older than their source.</summary>
/// <param name="pData">The imported coverage (its Files and ReportTime).</param>
/// <param name="pIndexedPaths">The source paths of the index.</param>
/// <returns>The names, as the report writes them, of the files with line data whose indexed source was written after the
/// report. Empty when the report time is not known. A file the index does not have, or whose source is gone, is not listed.</returns>
/// <remarks>The lines are never shifted to follow the newer source; the caller says "coverage older than the source".</remarks>
function StaleCoverageFiles(const pData: TCoverageData; const pIndexedPaths: TArray<string>): TArray<string>;

implementation

uses
  DRagLint.Core.CmdArgs, DRagLint.Core.Encoding, { TSourceFile }
  System.SysUtils, System.Classes, System.IOUtils, System.JSON,
  System.RegularExpressions, System.Generics.Collections, System.DateUtils,
  DRagLint.Core.CliError; // dl:unit DRagLint.Core.CliError accepted -- the verb reports an unknown flag with the shared cli_err_unknown_flag text every verb uses; the other CliError consts are other verbs' errors

const
  CVerb = 'import-coverage';
  CExitOk = 0;
  CExitFailure = 1;
  CExitUsage = 2;
  CExitUnknownFlag = 3;
  CFirstArg = 2; { ParamStr(1) is the verb }
  CSidecarSuffix = '.coverage.json';
  CSchema = 'coverage/2';
  CSchemaOld = 'coverage/1'; { still read; it has no line data }
  CIsoTime = 'yyyy-mm-dd"T"hh:nn:ss';
  CBinarySniff = 512;
  CByteFF = $FF; { with FE: the byte order mark of a UTF-16 file }
  CByteFE = $FE;
  CBinaryReport = ' is a binary file, not a text XML report: write the report with the DelphiCodeCoverage switches -xml -xmllines and import the CodeCoverage_Summary.xml';
  CNoLineData = 'no line data: write the report with -xml -xmllines (DelphiCodeCoverage), or use a Cobertura report with line rows';
  CStaleText = 'coverage older than the source';
  CFormatDelphi = 'delphicodecoverage';
  CFormatCobertura = 'cobertura';
  CPrioLine = 3;
  CPrioBlock = 2;
  CPrioOther = 1;
  CPrioNone = 0;
  CUsageLine = 'usage: drag-lint import-coverage --in <report.xml> [--in <report2.xml> ...] --db <file.sqlite> [--json]';
  CFormatsLine = 'reads text XML: the CodeCoverage_Summary.xml of DelphiCodeCoverage (-xml switch) or a Cobertura report';
  CNoUnitsHint = ' lists no unit. DelphiCodeCoverage cuts a dotted unit name at its last dot unless -ife comes before -u; put -ife before -u and run it again';
  CNothingRan = 'nothing in this report ran: 0 of %d line(s) in %d routine record(s). If the tests did run, the likely cause is a 64-bit ' +
    'program with the default load address, which DelphiCodeCoverage 1.0.15 cannot follow. Build the test program with ' +
    'dcc64 -K400000 --dynamic-base:off --high-entropy-va:off, or as 32-bit, and run the tool again';
  DOUBLED_PARTS = 2; { Foo.Foo }
  CClassMark = '@'; { ends the report's name of a class constructor or class destructor }
  CAnonymousMark = '$ActRec';
  CCompilerMark = '$';
  COperatorMark = '&op_';
  CInitialization = '.initialization';
  CFinalization = '.finalization';
  RE_TAG = '<(/?)([A-Za-z_][\w:.\-]*)((?:\s[^>]*?)?)(/?)>';
  RE_ATTR = '([\w:.\-]+)\s*=\s*(?:"([^"]*)"|''([^'']*)'')';
  RE_COUNTS = '\((\d+)\s*/\s*(\d+)\)';
  RE_LINEHITS = '<linehits>([\s\S]*?)</linehits>';
  RE_LINEHITS_FILE = '<file\s+name\s*=\s*"([^"]*)"\s*>([\s\S]*?)</file>';

type
  /// <summary>The flags import-coverage accepts.</summary>
  TCoverageFlag = (cfFile, cfDb, cfJson, cfHelp, cfOutputEncoding, cfIn);

const
  /// <summary>The spelling of each flag; the docs-sync guard reads this table.</summary>
  COVERAGE_FLAG_NAMES: array[TCoverageFlag] of string = ('--file', '--db', '--json', '--help', '--output-encoding', '--in');
  COVERAGE_VALUE_FLAGS = [cfFile, cfDb, cfOutputEncoding, cfIn];

type
  TCoverageOptions = record
    FilePaths: TArray<string>;
    DbPath: string;
    AsJson: Boolean;
    ShowHelp: Boolean;
  end;

  /// <summary>Collects line hits of several files and reports; a line is covered when any copy covers it.</summary>
  TLineAccumulator = class
  strict private
    FNames: TDictionary<string, string>;
    FLines: TObjectDictionary<string, TDictionary<Integer, Boolean>>;
    class function KeyOf(const pName: string): string; static;
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>Adds one line; a covered copy wins over an uncovered one.</summary>
    procedure Add(const pName: string; pLine: Integer; pCovered: Boolean);
    /// <summary>Adds every line of already folded files.</summary>
    procedure AddFiles(const pFiles: TArray<TCoverageFile>);
    /// <summary>The folded files, sorted by name.</summary>
    function Fold: TArray<TCoverageFile>;
  end;

constructor TLineAccumulator.Create;
begin
  inherited Create;
  FNames:= TDictionary<string, string>.Create;
  FLines:= TObjectDictionary<string, TDictionary<Integer, Boolean>>.Create([doOwnsValues]);
end;

destructor TLineAccumulator.Destroy;
begin
  FLines.Free;
  FNames.Free;
  inherited Destroy;
end;

class function TLineAccumulator.KeyOf(const pName: string): string;
begin
  Result:= pName.Replace('/', '\').ToLowerInvariant;
end;

procedure TLineAccumulator.Add(const pName: string; pLine: Integer; pCovered: Boolean);
begin
  var Key:= KeyOf(pName);
  var Map: TDictionary<Integer, Boolean>;
  if not FLines.TryGetValue(Key, Map) then
  begin
    Map:= TDictionary<Integer, Boolean>.Create;
    FLines.Add(Key, Map);
    FNames.Add(Key, pName);
  end;
  var Old: Boolean;
  if Map.TryGetValue(pLine, Old) then
    pCovered:= pCovered or Old;
  Map.AddOrSetValue(pLine, pCovered);
end;

procedure TLineAccumulator.AddFiles(const pFiles: TArray<TCoverageFile>);
begin
  for var F in pFiles do
    for var R in F.Ranges do
      for var L:= R.First to R.Last do
        Add(F.FileName, L, R.Covered);
end;

function TLineAccumulator.Fold: TArray<TCoverageFile>;
begin
  var Keys:= FLines.Keys.ToArray;
  TArray.Sort<string>(Keys);
  Result:= [];
  for var Key in Keys do
  begin
    var Map:= FLines[Key];
    var Nums:= Map.Keys.ToArray;
    TArray.Sort<Integer>(Nums);
    var Item: TCoverageFile;
    Item.FileName:= FNames[Key];
    Item.Ranges:= [];
    for var N in Nums do
    begin
      var Last:= Length(Item.Ranges) - 1;
      if (Last >= 0) and (Item.Ranges[Last].Last = N - 1) and (Item.Ranges[Last].Covered = Map[N]) then
        Item.Ranges[Last].Last:= N
      else
      begin
        var R: TCoverageRange;
        R.First:= N;
        R.Last:= N;
        R.Covered:= Map[N];
        Item.Ranges:= Item.Ranges + [R];
      end;
    end;
    Result:= Result + [Item];
  end;
end;

/// <summary>The sidecar file that holds the imported coverage of an index.</summary>
/// <param name="pDbPath">The index file.</param>
/// <returns>pDbPath + '.coverage.json'.</returns>
function CoverageSidecarPath(const pDbPath: string): string;
begin
  Result:= pDbPath + CSidecarSuffix;
end;

function Unescape(const pText: string): string;
begin
  Result:= pText.Replace('&lt;', '<').Replace('&gt;', '>').Replace('&quot;', '"').Replace('&apos;', '''').Replace('&amp;', '&');
end;

function AttrOf(const pAttrs, pName: string): string;
begin
  Result:= '';
  for var M in TRegEx.Matches(pAttrs, RE_ATTR) do
    if SameText(M.Groups[1].Value, pName) then
      Exit(Unescape(if M.Groups[2].Success then M.Groups[2].Value else M.Groups[3].Value));
end;

function PriorityOf(const pType: string): Integer;
begin
  if pType.ToLowerInvariant.StartsWith('line') then
    Result:= CPrioLine
  else if pType.ToLowerInvariant.StartsWith('block') then
    Result:= CPrioBlock
  else
    Result:= CPrioOther;
end;

type
  /// <summary>The method being read while the report is walked.</summary>
  TMethodState = record
    Open: Boolean;
    Name: string;
    Prio: Integer;
    Covered: Integer;
    Total: Integer;
    LineCovered: Integer;
    LineTotal: Integer;
  end;

procedure FinishMethod(var pMethod: TMethodState; const pFile, pClass: string; var pRoutines: TArray<TCoverageRoutine>);
begin
  if pMethod.Open then
  begin
    var Rec: TCoverageRoutine;
    Rec.FileName:= pFile;
    Rec.Name:= if pClass = '' then pMethod.Name else pClass + '.' + pMethod.Name;
    Rec.Covered:= if pMethod.Prio > CPrioNone then pMethod.Covered else pMethod.LineCovered;
    Rec.Total:= if pMethod.Prio > CPrioNone then pMethod.Total else pMethod.LineTotal;
    if (Rec.Total > 0) and (pFile <> '') then
      pRoutines:= pRoutines + [Rec];
  end;
  pMethod:= Default(TMethodState);
end;

{ True when the start of the file is not text: a zero byte outside a UTF-16 file (the binary report of -emma starts with EMMA, 0, 0). }
function LooksBinary(const pFile: string): Boolean;
begin
  Result:= False;
  var Head: TBytes;
  SetLength(Head, CBinarySniff);
  var Stream:= TFileStream.Create(pFile, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Head, Stream.Read(Head[0], CBinarySniff));
  finally
    Stream.Free;
  end;
  if (Length(Head) >= 2) and (((Head[0] = CByteFF) and (Head[1] = CByteFE)) or ((Head[0] = CByteFE) and (Head[1] = CByteFF))) then
    Exit;
  for var B in Head do
    if B = 0 then
      Exit(True);
end;

{ Reads the <linehits> block of -xmllines: <file name="U.pas">12=1;13=0;...</file>. The text between the tags is the data. }
procedure ReadLineHits(const pText: string; pAcc: TLineAccumulator);
begin
  var FileRe:= TRegEx.Create(RE_LINEHITS_FILE);
  for var Block in TRegEx.Matches(pText, RE_LINEHITS) do
    for var F in FileRe.Matches(Block.Groups[1].Value) do
    begin
      var Name:= Unescape(F.Groups[1].Value);
      for var Item in F.Groups[2].Value.Split([';']) do
      begin
        var P:= Item.IndexOf('=');
        if P > 0 then
        begin
          var Line:= StrToIntDef(Item.Substring(0, P).Trim, 0);
          if Line > 0 then
            pAcc.Add(Name, Line, StrToIntDef(Item.Substring(P + 1).Trim, 0) > 0);
        end;
      end;
    end;
end;

{ A Cobertura <line number hits>: counts it in the open method and keeps it as a line hit of the current file. }
procedure NoteLine(const pAttrs, pFile: string; var pMethod: TMethodState; var pSawLine: Boolean; pAcc: TLineAccumulator);
begin
  var Hits:= if AttrOf(pAttrs, 'hits') <> '' then AttrOf(pAttrs, 'hits') else AttrOf(pAttrs, 'hit');
  if pMethod.Open then
  begin
    pSawLine:= True;
    Inc(pMethod.LineTotal);
    if StrToIntDef(Hits, 0) > 0 then
      Inc(pMethod.LineCovered);
  end;
  var Num:= StrToIntDef(AttrOf(pAttrs, 'number'), 0);
  if (Num > 0) and (pFile <> '') then
    pAcc.Add(pFile, Num, StrToIntDef(Hits, 0) > 0);
end;
/// <summary>Reads a coverage report (the XML of DelphiCodeCoverage, or Cobertura XML).</summary>
/// <param name="pFile">The report; read as text.</param>
/// <param name="pData">The records on success.</param>
/// <param name="pError">Why it failed; '' on success.</param>
/// <returns>True when at least one routine record was found.</returns>
type
  TReportTag = (tkOther, tkReport, tkSrcFile, tkClass, tkMethod, tkCoverage, tkLine);

const
  REPORT_TAG_NAMES: array[TReportTag] of string = ('', 'report', 'srcfile', 'class', 'method', 'coverage', 'line');

{ The element name (lower case) as a kind; tkOther for every element the reader does not use. }
function TagKindOf(const pName: string): TReportTag;
begin
  Result:= tkOther;
  for var K:= Succ(Low(TReportTag)) to High(TReportTag) do
    if REPORT_TAG_NAMES[K] = pName then
      Exit(K);
end;
function ParseCoverageReport(const pFile: string; out pData: TCoverageData; out pError: string): Boolean;
begin
  pData:= Default(TCoverageData);
  pError:= '';
  var Text:= '';
  try
    if LooksBinary(pFile) then
    begin
      pError:= pFile + CBinaryReport;
      Exit(False);
    end;
    Text:= TSourceFile.ReadAllText(pFile);
    pData.ReportTime:= TFile.GetLastWriteTime(pFile);
  except
    on E: Exception do
    begin
      pError:= 'cannot read ' + pFile + ': ' + E.Message;
      Exit(False);
    end;
  end;
  var CurFile:= '';
  var CurClass:= '';
  var Method:= Default(TMethodState);
  var SawSrcFile:= False;
  var SawReport:= False;
  var SawLine:= False;
  var CountsRe:= TRegEx.Create(RE_COUNTS);
  var Acc:= TLineAccumulator.Create;
  try
  for var Tag in TRegEx.Matches(Text, RE_TAG) do
  begin
    var Closing:= Tag.Groups[1].Value = '/';
    var Name:= Tag.Groups[2].Value.ToLowerInvariant;
    var Attrs:= Tag.Groups[3].Value;
    var SelfClosing:= Tag.Groups[4].Value = '/';
    var Kind:= TagKindOf(Name);
    if Closing then
    begin
      case Kind of
        tkMethod: FinishMethod(Method, CurFile, CurClass, pData.Routines);
        tkClass: CurClass:= '';
        tkSrcFile: CurFile:= '';
      end;
      Continue;
    end;
    case Kind of
      tkReport: SawReport:= True;
      tkSrcFile:
        begin
          SawSrcFile:= True;
          CurFile:= AttrOf(Attrs, 'name');
        end;
      tkClass:
        begin
          CurClass:= AttrOf(Attrs, 'name');
          if AttrOf(Attrs, 'filename') <> '' then
            CurFile:= AttrOf(Attrs, 'filename');
          if SelfClosing then
            CurClass:= '';
        end;
      tkMethod:
        begin
          FinishMethod(Method, CurFile, CurClass, pData.Routines);
          Method.Open:= True;
          Method.Name:= AttrOf(Attrs, 'name');
          if SelfClosing then
            FinishMethod(Method, CurFile, CurClass, pData.Routines);
        end;
      tkCoverage:
        if Method.Open then
        begin
          var Prio:= PriorityOf(AttrOf(Attrs, 'type'));
          var Counts:= CountsRe.Match(AttrOf(Attrs, 'value'));
          if Counts.Success and (Prio > Method.Prio) then
          begin
            Method.Prio:= Prio;
            Method.Covered:= StrToIntDef(Counts.Groups[1].Value, 0);
            Method.Total:= StrToIntDef(Counts.Groups[2].Value, 0);
          end;
        end;
      tkLine: NoteLine(Attrs, CurFile, Method, SawLine, Acc);
    end;

  end;
  ReadLineHits(Text, Acc);
  pData.Files:= Acc.Fold;
  finally
    Acc.Free;
  end;
  FinishMethod(Method, CurFile, CurClass, pData.Routines);
  pData.Source:= ExpandFileName(pFile);
  pData.Format:= if SawSrcFile or SawReport then CFormatDelphi else CFormatCobertura;
  Result:= Length(pData.Routines) > 0;
  if (not Result) and SawReport and (not SawSrcFile) then
    pError:= pFile + CNoUnitsHint
  else if (not Result) and (not SawSrcFile) and (not SawLine) then
    pError:= 'no coverage records in ' + pFile + ' (' + CVerb + ' ' + CFormatsLine + ')'
  else if not Result then
    pError:= 'no routine with counted lines in ' + pFile;
end;

function SaveCoverageSidecar(const pDbPath: string; const pData: TCoverageData; out pError: string): Boolean;
begin
  pError:= '';
  var Root:= TJSONObject.Create;
  try
    Root.AddPair('schema', CSchema);
    Root.AddPair('source', pData.Source);
    Root.AddPair('format', pData.Format);
    if pData.ReportTime > 0 then
      Root.AddPair('report_time', FormatDateTime(CIsoTime, pData.ReportTime));
    if pData.IndexTime > 0 then
      Root.AddPair('index_time', FormatDateTime(CIsoTime, pData.IndexTime));
    var FilesArr:= TJSONArray.Create;
    Root.AddPair('files', FilesArr);
    for var F in pData.Files do
    begin
      var FO:= TJSONObject.Create;
      FO.AddPair('file', F.FileName);
      var Ranges:= TJSONArray.Create;
      FO.AddPair('ranges', Ranges);
      for var R in F.Ranges do
      begin
        var Triple:= TJSONArray.Create;
        Triple.Add(R.First);
        Triple.Add(R.Last);
        Triple.Add(Ord(R.Covered));
        Ranges.AddElement(Triple);
      end;
      FilesArr.AddElement(FO);
    end;
    var Arr:= TJSONArray.Create;
    Root.AddPair('routines', Arr);
    for var R in pData.Routines do
    begin
      var O:= TJSONObject.Create;
      O.AddPair('file', R.FileName);
      O.AddPair('name', R.Name);
      O.AddPair('covered', TJSONNumber.Create(R.Covered));
      O.AddPair('total', TJSONNumber.Create(R.Total));
      Arr.AddElement(O);
    end;
    try
      TFile.WriteAllText(CoverageSidecarPath(pDbPath), Root.ToJSON, TEncoding.UTF8);
    except
      on E: Exception do
      begin
        pError:= 'cannot write ' + CoverageSidecarPath(pDbPath) + ': ' + E.Message;
        Exit(False);
      end;
    end;
  finally
    Root.Free;
  end;
  Result:= True;
end;

{ The schema 2 parts: times and line ranges. A schema 1 document has none of them and reads as "no line data". }
procedure ReadSidecarLines(const pRoot: TJSONObject; var pData: TCoverageData);
begin
  if not TryISO8601ToDate(pRoot.GetValue<string>('report_time', ''), pData.ReportTime, True) then
    pData.ReportTime:= 0;
  if not TryISO8601ToDate(pRoot.GetValue<string>('index_time', ''), pData.IndexTime, True) then
    pData.IndexTime:= 0;
  var Arr:= pRoot.GetValue('files') as TJSONArray;
  if Arr = nil then
    Exit;
  for var V in Arr do
  begin
    var FO:= V as TJSONObject;
    var Item: TCoverageFile;
    Item.FileName:= FO.GetValue<string>('file', '');
    Item.Ranges:= [];
    var Ranges:= FO.GetValue('ranges') as TJSONArray;
    if Ranges <> nil then
      for var T in Ranges do
      begin
        var Triple:= T as TJSONArray;
        var R: TCoverageRange;
        R.First:= Triple[0].GetValue<Integer>;
        R.Last:= Triple[1].GetValue<Integer>;
        R.Covered:= Triple[2].GetValue<Integer> <> 0;
        Item.Ranges:= Item.Ranges + [R];
      end;
    pData.Files:= pData.Files + [Item];
  end;
end;

function LoadCoverageSidecar(const pDbPath: string; out pData: TCoverageData): Boolean;
begin
  pData:= Default(TCoverageData);
  Result:= False;
  if not FileExists(CoverageSidecarPath(pDbPath)) then
    Exit;
  var Root:= TJSONObject.ParseJSONValue(TSourceFile.ReadAllText(CoverageSidecarPath(pDbPath), TEncoding.UTF8)) as TJSONObject;
  try
    if (Root = nil) or ((Root.GetValue<string>('schema', '') <> CSchema) and (Root.GetValue<string>('schema', '') <> CSchemaOld)) then
      Exit;
    pData.Source:= Root.GetValue<string>('source', '');
    pData.Format:= Root.GetValue<string>('format', '');
    ReadSidecarLines(Root, pData);
    var Arr:= Root.GetValue('routines') as TJSONArray;
    if Arr = nil then
      Exit;
    for var V in Arr do
    begin
      var O:= V as TJSONObject;
      var Rec: TCoverageRoutine;
      Rec.FileName:= O.GetValue<string>('file', '');
      Rec.Name:= O.GetValue<string>('name', '');
      Rec.Covered:= O.GetValue<Integer>('covered', 0);
      Rec.Total:= O.GetValue<Integer>('total', 0);
      pData.Routines:= pData.Routines + [Rec];
    end;
    Result:= True;
  finally
    Root.Free;
  end;
end;

function BaseKey(const pPath: string): string;
begin
  Result:= ExtractFileName(pPath.Replace('/', '\')).ToLowerInvariant;
end;

type
  /// <summary>Finds the indexed routines a report record can mean.</summary>
  /// <remarks>Reads the routine rows only; the caller keeps ownership of them.</remarks>
  TCoverageMatcher = class
  strict private
    FRows: TArray<TMetricRow>;
    FNames: TArray<string>;
    FByFile: TObjectDictionary<string, TList<Integer>>;
    FSuffixNames: Boolean;
    function FileKeyOf(const pRecord: TCoverageRoutine): string;
  public
    /// <summary>Groups the routines by file.</summary>
    /// <param name="pRows">The routine rows of the index.</param>
    /// <param name="pSuffixNames">True when a record may leave out the outer names (Cobertura); DelphiCodeCoverage writes the full class path.</param>
    constructor Create(const pRows: TArray<TMetricRow>; pSuffixNames: Boolean);
    destructor Destroy; override;
    /// <summary>The routines a record can mean.</summary>
    /// <param name="pRecord">The report record.</param>
    /// <returns>Indexes into the rows; exactly one entry = a certain match.</returns>
    function Candidates(const pRecord: TCoverageRoutine): TArray<Integer>;
  end;

{ The report's name without the unit in braces, the type arguments and the class-constructor mark, in lower case. }
function PlainName(const pName: string): string;
begin
  var Text:= TStringBuilder.Create;
  try
    var Depth:= 0;
    for var C in pName.Substring(if pName.StartsWith('{') then pName.IndexOf('}') + 1 else 0) do
      if C = '<' then
        Inc(Depth)
      else if C = '>' then
        Dec(Depth)
      else if Depth = 0 then
        Text.Append(C);
    Result:= Text.ToString.TrimRight([CClassMark]).ToLowerInvariant;
  finally
    Text.Free;
  end;
end;

{ All names in lower case; pRow is the indexed qualified name. }
function SameRoutine(const pRow, pUnit, pName: string): Boolean;
begin
  Result:= (pRow = pName) or (pRow = pUnit + '.' + pName);
end;

{ pName is foo.foo, which the report writes for a plain or a nested routine foo. }
function IsDoubledRoutine(const pRow: string; pNested: Boolean; const pUnit, pName: string): Boolean;
begin
  var Bare:= pName.Substring(pName.IndexOf('.') + 1);
  Result:= (pRow = pUnit + '.' + Bare) or (pNested and pRow.EndsWith('.' + Bare));
end;
constructor TCoverageMatcher.Create(const pRows: TArray<TMetricRow>; pSuffixNames: Boolean);
begin
  inherited Create;
  FRows:= pRows;
  FSuffixNames:= pSuffixNames;
  FByFile:= TObjectDictionary<string, TList<Integer>>.Create([doOwnsValues]);
  SetLength(FNames, Length(pRows));
  for var K:= 0 to High(pRows) do
  begin
    FNames[K]:= pRows[K].Name.ToLowerInvariant;
    var Rows: TList<Integer>;
    if not FByFile.TryGetValue(BaseKey(pRows[K].FilePath), Rows) then
    begin
      Rows:= TList<Integer>.Create;
      FByFile.Add(BaseKey(pRows[K].FilePath), Rows);
    end;
    Rows.Add(K);
  end;
end;

destructor TCoverageMatcher.Destroy;
begin
  FByFile.Free;
  inherited;
end;

{ A unit in braces before the name tells the file better than the srcfile does: the code of a generic is listed under the unit that uses it. }
function TCoverageMatcher.FileKeyOf(const pRecord: TCoverageRoutine): string;
begin
  if not pRecord.Name.StartsWith('{') then
    Exit(BaseKey(pRecord.FileName));
  var UnitName:= pRecord.Name.Substring(1, pRecord.Name.IndexOf('}') - 1).ToLowerInvariant;
  Result:= UnitName + '.pas';
  if not FByFile.ContainsKey(Result) then
    Result:= UnitName + '.dpr';
end;

function TCoverageMatcher.Candidates(const pRecord: TCoverageRoutine): TArray<Integer>;
begin
  Result:= [];
  var Rows: TList<Integer>;
  if not FByFile.TryGetValue(FileKeyOf(pRecord), Rows) then
    Exit;
  var Name:= PlainName(pRecord.Name);
  var UnitName:= ChangeFileExt(FileKeyOf(pRecord), '');
  var Parts:= Name.Split(['.']);
  var IsDoubled:= (Length(Parts) = DOUBLED_PARTS) and (Parts[0] = Parts[1]);
  for var K in Rows do
    if SameRoutine(FNames[K], UnitName, Name) or (IsDoubled and IsDoubledRoutine(FNames[K], FRows[K].Nested, UnitName, Name)) then
      Result:= Result + [K];
  if (Length(Result) = 0) and FSuffixNames then
    for var K in Rows do
      if FNames[K].EndsWith('.' + Name) or Name.EndsWith('.' + FNames[K]) then
        Result:= Result + [K];
end;

{ Why a record of an indexed file has no routine of its own in the index; '' when its name is an ordinary one. }
function NamelessReason(const pName: string): string;
begin
  var Lower:= pName.ToLowerInvariant;
  if pName.Contains(CAnonymousMark) then
    Result:= 'anonymous method(s) of ' + pName.Substring(0, pName.IndexOf(CAnonymousMark))
  else if pName.Contains(CCompilerMark) then
    Result:= 'code the compiler made'
  else if pName.Contains(COperatorMark) then
    Result:= 'operator, under the name the compiler gives it'
  else if Lower.EndsWith(CInitialization) or Lower.EndsWith(CFinalization) then
    Result:= 'start or finish code of a unit, or the main block of a program'
  else
    Result:= '';
end;

{ Gives the record to the routine; of two records the one with the larger covered share stays. }
procedure TakeRecord(var pRoutine: TRoutineCoverage; const pRecord: TCoverageRoutine);
begin
  if pRoutine.HasData and (Int64(pRecord.Covered) * pRoutine.Total <= Int64(pRoutine.Covered) * pRecord.Total) then
    Exit;
  pRoutine.HasData:= True;
  pRoutine.Covered:= pRecord.Covered;
  pRoutine.Total:= pRecord.Total;
end;

{ The report's files that the index does not have, each once. }
function FilesNotIn(const pKnown: TDictionary<string, Boolean>; const pRecords: TArray<TCoverageRoutine>): TArray<string>;
begin
  Result:= [];
  var Seen:= TDictionary<string, Boolean>.Create;
  try
    for var Rec in pRecords do
      if (not pKnown.ContainsKey(BaseKey(Rec.FileName))) and Seen.TryAdd(BaseKey(Rec.FileName), True) then
        Result:= Result + [Rec.FileName];
  finally
    Seen.Free;
  end;
end;

function MatchCoverage(const pRoutines: TArray<TMetricRow>; const pIndexedFiles: TArray<string>;
  const pData: TCoverageData): TCoverageMatch;
begin
  Result:= Default(TCoverageMatch);
  SetLength(Result.Routines, Length(pRoutines));
  for var K:= 0 to High(pRoutines) do
    Result.Routines[K].Row:= pRoutines[K];
  var Known:= TDictionary<string, Boolean>.Create;
  var Matcher:= TCoverageMatcher.Create(pRoutines, pData.Format = CFormatCobertura);
  try
    for var F in pIndexedFiles do
      Known.AddOrSetValue(BaseKey(F), True);
    for var Rec in pData.Routines do
    begin
      var Found:= Matcher.Candidates(Rec);
      var Reason:= NamelessReason(Rec.Name);
      if Length(Found) > 1 then
        Reason:= Format('%d indexed routines have this name', [Length(Found)]);
      var Listed:= Rec.FileName + ': ' + Rec.Name;
      if Length(Found) = 1 then
      begin
        Inc(Result.MatchedCount);
        if not Result.Routines[Found[0]].HasData then
          Inc(Result.MatchedRoutineCount);
        TakeRecord(Result.Routines[Found[0]], Rec);
      end
      else if (Reason <> '') and Known.ContainsKey(BaseKey(Rec.FileName)) then
        Result.UnknownRoutines:= Result.UnknownRoutines + [Listed + ' (' + Reason + ')']
      else
        Result.UnmatchedRoutines:= Result.UnmatchedRoutines + [Listed];
    end;
    Result.UnmatchedFiles:= FilesNotIn(Known, pData.Routines);
  finally
    Matcher.Free;
    Known.Free;
  end;
end;

{ The warning for a report in which no line ran; '' when at least one did. }
function NothingRanWarning(const pData: TCoverageData): string;
begin
  var Lines:= 0;
  for var Rec in pData.Routines do
  begin
    if Rec.Covered > 0 then
      Exit('');
    Inc(Lines, Rec.Total);
  end;
  Result:= Format(CNothingRan, [Lines, Length(pData.Routines)]);
end;

/// <summary>Lists the files whose coverage is older than their source.</summary>
/// <param name="pData">The imported coverage (its Files and ReportTime).</param>
/// <param name="pIndexedPaths">The source paths of the index.</param>
/// <returns>The names, as the report writes them, of the files with line data whose indexed source was written after the
/// report. Empty when the report time is not known. A file the index does not have, or whose source is gone, is not listed.</returns>
/// <remarks>The lines are never shifted to follow the newer source; the caller says "coverage older than the source".</remarks>
function StaleCoverageFiles(const pData: TCoverageData; const pIndexedPaths: TArray<string>): TArray<string>;
begin
  Result:= [];
  if pData.ReportTime <= 0 then
    Exit;
  for var F in pData.Files do
    for var Path in pIndexedPaths do
      if (BaseKey(Path) = BaseKey(F.FileName)) and FileExists(Path) and (TFile.GetLastWriteTime(Path) > pData.ReportTime) then
      begin
        Result:= Result + [F.FileName];
        Break;
      end;
end;

{ The line-data files of the report that the index does not have, each once. }
function LineFilesNotIn(const pData: TCoverageData; const pIndexedPaths: TArray<string>): TArray<string>;
begin
  Result:= [];
  var Known:= TDictionary<string, Boolean>.Create;
  try
    for var Path in pIndexedPaths do
      Known.AddOrSetValue(BaseKey(Path), True);
    for var F in pData.Files do
      if not Known.ContainsKey(BaseKey(F.FileName)) then
        Result:= Result + [F.FileName];
  finally
    Known.Free;
  end;
end;

{ Counts the lines of the line data: covered and counted. }
procedure CountLines(const pData: TCoverageData; out pCovered, pCounted: Integer);
begin
  pCovered:= 0;
  pCounted:= 0;
  for var F in pData.Files do
    for var R in F.Ranges do
    begin
      Inc(pCounted, R.Last - R.First + 1);
      if R.Covered then
        Inc(pCovered, R.Last - R.First + 1);
    end;
end;

{ Joins the reports of several --in into one picture: records are kept, a line is covered when any report covers it. }
function MergeReports(const pParts: TArray<TCoverageData>): TCoverageData;
begin
  Result:= Default(TCoverageData);
  var Acc:= TLineAccumulator.Create;
  try
    for var Part in pParts do
    begin
      Result.Source:= if Result.Source = '' then Part.Source else Result.Source + '; ' + Part.Source;
      Result.Format:= if (Result.Format = '') or (Result.Format = Part.Format) then Part.Format else 'mixed';
      Result.Routines:= Result.Routines + Part.Routines;
      Acc.AddFiles(Part.Files);
      if (Result.ReportTime = 0) or ((Part.ReportTime > 0) and (Part.ReportTime < Result.ReportTime)) then
        Result.ReportTime:= Part.ReportTime;
    end;
    Result.Files:= Acc.Fold;
  finally
    Acc.Free;
  end;
end;
{ ---- the verb ---- }

function Usage(const pWhy: string): Integer;
begin
  Writeln(ErrOutput, 'ERROR: ' + CVerb + ': ' + pWhy);
  Writeln(ErrOutput, CUsageLine);
  Writeln(ErrOutput, CFormatsLine);
  Result:= CExitUsage;
end;

function ParseArgs(const pArgs: TArray<string>; out pOpts: TCoverageOptions; out pError, pBadFlag: string): Boolean;
begin
  pOpts:= Default(TCoverageOptions);
  pError:= '';
  pBadFlag:= '';
  var I:= 0;
  while I <= High(pArgs) do
  begin
    var Tok:= pArgs[I];
    var Flag:= cfFile;
    var Known:= False;
    for var F:= Low(TCoverageFlag) to High(TCoverageFlag) do
      if Tok = COVERAGE_FLAG_NAMES[F] then
      begin
        Flag:= F;
        Known:= True;
      end;
    if (not Known) and ((Tok = '-h') or (Tok = '/?')) then
    begin
      Flag:= cfHelp;
      Known:= True;
    end;
    if not Known then
    begin
      pBadFlag:= Tok;
      pError:= 'Unknown argument: ' + Tok;
      Exit(False);
    end;
    var Value:= '';
    if Flag in COVERAGE_VALUE_FLAGS then
    begin
      if (I + 1 > High(pArgs)) or pArgs[I + 1].StartsWith('--') then
      begin
        pError:= Tok + ' needs a value';
        Exit(False);
      end;
      Inc(I);
      Value:= pArgs[I];
    end;
    case Flag of
      cfFile, cfIn: pOpts.FilePaths:= pOpts.FilePaths + [ExpandFileName(Value)];
      cfDb: pOpts.DbPath:= ExpandFileName(Value);
      cfJson: pOpts.AsJson:= True;
      cfHelp: pOpts.ShowHelp:= True;
      cfOutputEncoding: ; { consumed before the dispatch; accepted so it is not "unknown" }
    end;
    Inc(I);
  end;
  Result:= True;
end;

function ListJson(const pItems: TArray<string>): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var S in pItems do
    Result.Add(S);
end;

procedure WriteSummary(const pOpts: TCoverageOptions; const pData: TCoverageData; const pMatch: TCoverageMatch; pIndexedRoutines: Integer;
  const pIndexedPaths: TArray<string>);
begin
  var Uncovered:= pIndexedRoutines - pMatch.MatchedRoutineCount;
  var Warning:= NothingRanWarning(pData);
  var LinesCovered, LinesCounted: Integer;
  CountLines(pData, LinesCovered, LinesCounted);
  var Stale:= StaleCoverageFiles(pData, pIndexedPaths);
  var OutsideIndex:= LineFilesNotIn(pData, pIndexedPaths);
  if pOpts.AsJson then
  begin
    var O:= TJSONObject.Create;
    try
      O.AddPair('format', pData.Format);
      O.AddPair('sidecar', CoverageSidecarPath(pOpts.DbPath));
      O.AddPair('records', TJSONNumber.Create(Length(pData.Routines)));
      O.AddPair('matched', TJSONNumber.Create(pMatch.MatchedCount));
      O.AddPair('matched_routines', TJSONNumber.Create(pMatch.MatchedRoutineCount));
      O.AddPair('unmatched_records', TJSONNumber.Create(Length(pMatch.UnmatchedRoutines)));
      O.AddPair('unknown_records', TJSONNumber.Create(Length(pMatch.UnknownRoutines)));
      O.AddPair('indexed_routines_without_record', TJSONNumber.Create(Uncovered));
      O.AddPair('line_data', TJSONBool.Create(Length(pData.Files) > 0));
      O.AddPair('line_files', TJSONNumber.Create(Length(pData.Files)));
      O.AddPair('lines_counted', TJSONNumber.Create(LinesCounted));
      O.AddPair('lines_covered', TJSONNumber.Create(LinesCovered));
      O.AddPair('line_files_not_in_index', ListJson(OutsideIndex));
      O.AddPair('stale_files', ListJson(Stale));
      if Length(pData.Files) = 0 then
        O.AddPair('line_note', CNoLineData);
      O.AddPair('unmatched_files', ListJson(pMatch.UnmatchedFiles));
      O.AddPair('unmatched_routines', ListJson(pMatch.UnmatchedRoutines));
      O.AddPair('unknown_routines', ListJson(pMatch.UnknownRoutines));
      if Warning <> '' then
        O.AddPair('warning', Warning);
      Writeln(O.ToJSON);
    finally
      O.Free;
    end;
    Exit;
  end;
  Writeln(Format('import-coverage: %d routine record(s) read (%s) -> %s', [Length(pData.Routines), pData.Format, CoverageSidecarPath(pOpts.DbPath)]));
  Writeln(Format('matched: %d of %d record(s), to %d routine(s); did not match: %d; unknown: %d', [pMatch.MatchedCount, Length(pData.Routines),
    pMatch.MatchedRoutineCount, Length(pMatch.UnmatchedRoutines), Length(pMatch.UnknownRoutines)]));
  Writeln(Format('indexed routines without a record: %d of %d', [Uncovered, pIndexedRoutines]));
  if Length(pData.Files) = 0 then
    Writeln(CNoLineData)
  else
  begin
    Writeln(Format('line data: %d of %d line(s) ran, in %d file(s)', [LinesCovered, LinesCounted, Length(pData.Files)]));
    for var F in OutsideIndex do
      Writeln('  line file not in the index: ' + F);
    for var F in Stale do
      Writeln('  ' + CStaleText + ': ' + F);
  end;
  Writeln(Format('unmatched file(s): %d', [Length(pMatch.UnmatchedFiles)]));
  for var F in pMatch.UnmatchedFiles do
    Writeln('  file ' + F);
  Writeln(Format('unmatched record(s): %d', [Length(pMatch.UnmatchedRoutines)]));
  for var R in pMatch.UnmatchedRoutines do
    Writeln('  record ' + R);
  Writeln(Format('unknown record(s): %d', [Length(pMatch.UnknownRoutines)]));
  for var R in pMatch.UnknownRoutines do
    Writeln('  unknown ' + R);
  if Warning <> '' then
    Writeln(ErrOutput, 'WARNING: ' + CVerb + ': ' + Warning);
end;

function Execute(const pOpts: TCoverageOptions): Integer;
begin
  var Parts: TArray<TCoverageData>:= [];
  var Err: string;
  for var Path in pOpts.FilePaths do
  begin
    var Part: TCoverageData;
    if not ParseCoverageReport(Path, Part, Err) then
      Exit(Usage(Err));
    Parts:= Parts + [Part];
  end;
  var Data:= MergeReports(Parts);
  if FileExists(pOpts.DbPath) then
    Data.IndexTime:= TFile.GetLastWriteTime(pOpts.DbPath);
  var Report: TMetricsReport;
  try
    Report:= LoadMetrics(pOpts.DbPath, DefaultMetricsOptions);
  except
    on E: EMetricsError do
      Exit(Usage(E.Message));
  end;
  var Files: TArray<string>:= [];
  for var U in Report.Units do
    Files:= Files + [U.FilePath];
  var Match:= MatchCoverage(Report.Routines, Files, Data);
  if not SaveCoverageSidecar(pOpts.DbPath, Data, Err) then
  begin
    Writeln(ErrOutput, 'ERROR: ' + CVerb + ': ' + Err);
    Exit(CExitFailure);
  end;
  WriteSummary(pOpts, Data, Match, Length(Report.Routines), Files);
  Result:= CExitOk;
end;

function RunCoverageVerb: Integer;
begin
  var Args: TArray<string>:= [];
  for var I:= CFirstArg to ParamCount do
    Args:= Args + [ParamStr(I)];
  var Opts: TCoverageOptions;
  var Err, Bad: string;
  if not ParseArgs(Args, Opts, Err, Bad) then
  begin
    if Bad <> '' then
    begin
      WriteUnknownOption(Bad);
      Result:= CExitUnknownFlag;
    end
    else
      Result:= Usage(Err);
  end
  else if Opts.ShowHelp then
  begin
    Writeln(CUsageLine);
    Writeln(CFormatsLine);
    Result:= CExitOk;
  end
  else if Length(Opts.FilePaths) = 0 then
    Result:= Usage('give --in <report.xml>')
  else if Opts.DbPath = '' then
    Result:= Usage('give --db <file.sqlite>')
  else
  begin
    var Missing:= '';
    for var Path in Opts.FilePaths do
      if (Missing = '') and (not FileExists(Path)) then
        Missing:= Path;
    Result:= if Missing <> '' then Usage('report not found: ' + Missing) else Execute(Opts);
  end;
end;

end.
