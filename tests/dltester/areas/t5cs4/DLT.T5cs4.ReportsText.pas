unit DLT.T5cs4.ReportsText;

/// <summary>Twin of tests\plugin\run_reports_text.ps1: the DUnitX cases of tests\reportstext (ReportTextTests.Cases ported verbatim
/// apart from the fixture names, the t5cs4 category and FixtureDir; LogPathTests.Cases) linked in-process over
/// src\delphi-plugin\DragLint.Plugin.ReportText.pas + LogPaths.pas, plus the runner's two-way catalog guard.</summary>
/// <remarks>47 tests: 43 ReportText cases + 3 LogPath cases (the runner's "N passed, 0 failed") + 1 catalog guard. Category t5cs4.</remarks>

{ DUnitX cases for DragLint.Plugin.ReportText -- the IDE-free half of the
  drag-lint > Reports submenu.

  WHAT IS PINNED, AND WHY EACH ONE IS A SILENT FAILURE IF IT BREAKS:

    the DocInsight block must never contain the autodoc provenance marker.
      Autodoc preserves UNMARKED content byte-for-byte; a pasted report that
      carried the marker would be treated as generated and rewritten or
      dropped on the next Auto Doc run, with nothing to say it happened.

    "+N more ... not shown" must survive the conversion. A count in the
      header that is larger than the rows printed is only honest while the
      disclosure line is there.

    the target sent for a DFM control must be <FormInstance>.<Control>.
      typeat answers Unit.TForm.Control; feeds-from and lands-where refuse
      that form (measured 2026-10-05 against the frozen ORM3 clones: exit 1,
      "no form or data module named Blueprint4"), and accept the instance
      form (exit 0).

    a stale-index reindex offered by the menu must be incremental and never a
      folder target. ParseReindexCommands accepts exactly the two shapes
      Ask-Report.ps1 prints and nothing else. }

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Report question catalog: every id once, menu-safe captions, group captions, FindById.</summary>
  [TestFixture]
  [Category('t5cs4')]
  TDLT5cs4ReportCatalogTests = class
  public
    [Test] procedure CatalogHasEveryQuestionOnce;
    [Test] procedure CaptionsAreMenuSafe;
    [Test] procedure EveryKindHasAGroupCaption;
    [Test] procedure FindByIdWorks;
  end;

  /// <summary>DocInsight formatter of an Ask-Report answer (remarks block, wrapping, scrubbing, the charts\fixtures\docinsight pairs).</summary>
  [TestFixture]
  [Category('t5cs4')]
  TDLT5cs4ReportFormatterTests = class
  public
    [Test] procedure BlockIsRemarksWithTripleSlashLines;
    [Test] procedure FirstSentenceNamesQuestionTargetAndDate;
    [Test] procedure LongLinesAreWrapped;
    [Test] procedure NonAsciiIsScrubbed;
    [Test] procedure NeverEmitsAutodocMarker;
    [Test] procedure MoreNotShownIsPreserved;
    [Test] procedure EmptyAnswerSaysSo;
    [Test] procedure RowsRenderFileInParentheses;
    [Test] procedure HeaderAndNoiseLinesAreDropped;
    [Test] procedure XmlSpecialCharsAreEscaped;
    [Test] procedure RoundTripTraceStaysReadable;
    [Test] procedure HeaderSentenceFromAnswerIsUsed;
    [Test] procedure CommandLineIsEmittedUnwrappedAndEscaped;
    [Test] procedure LegacyAnswerIsUnchanged;
    [Test] procedure HeaderFixtureMatchesPowerShellPort;
  end;

  /// <summary>IDE-free glue: typeat / DFM root parsing, targets, command lines, reindex command parsing.</summary>
  [TestFixture]
  [Category('t5cs4')]
  TDLT5cs4ReportGlueTests = class
  public
    [Test] procedure TypeAtResolvedIsRead;
    [Test] procedure TypeAtGarbageGivesEmpty;
    [Test] procedure DfmRootObjectIsParsed;
    [Test] procedure FormControlTargetUsesInstanceName;
    [Test] procedure FormControlTargetLeavesOthersAlone;
    [Test] procedure UnitNameOfMemberQName;
    [Test] procedure OnlyControlQuestionsConvert;
    [Test] procedure TargetValidation;
    [Test] procedure CmdLineCarriesEveryArgument;
    [Test] procedure CmdLineCarriesToOnlyWhenGiven;
    [Test] procedure CmdLineOmitsOpenForTheChartPanel;
    [Test] procedure OnlyPathTakesSecondRoutine;
    [Test] procedure ReasonStripsPrefix;
    [Test] procedure CmdLineEscapesEmbeddedQuote;
    [Test] procedure CmdLineEscapesTrailingBackslash;
    [Test] procedure CmdLineSplitsBackToTheValues;
    [Test] procedure OldEngineWithoutAskIsNamed;
    [Test] procedure OtherSetupFailuresAreNotAnOldEngine;
    [Test] procedure ReindexCommandsAreParsed;
    [Test] procedure FolderTargetIndexIsNeverAccepted;
  end;

  /// <summary>Pins which question a Reports menu click asks (1.51.2 RPT): the
  /// index bound when the item was built, never the click's Sender or the
  /// item's Tag, which the IDE's main menu does not hand back intact.</summary>
  [TestFixture]
  [Category('t5cs4')]
  TDLT5cs4ReportClickTests = class
  public
    [Test] procedure NonMenuSenderStillAsksTheBoundQuestion;
    [Test] procedure OverwrittenTagStillAsksTheBoundQuestion;
    [Test] procedure EveryCatalogIndexResolves;
    [Test] procedure OutOfRangeIndexSaysWhy;
  end;

  /// <summary>tests\reportstext\LogPathTests.Cases: every plugin log lives in %LOCALAPPDATA%\drag-lint\logs.</summary>
  [TestFixture]
  [Category('t5cs4')]
  TDLT5cs4LogPathTests = class
  public
    [Test] procedure LogPathIsUnderLocalAppDataLogs;
    [Test] procedure LogPathToleratesTrailingBackslash;
    [Test] procedure LogPathCreatesTheLogsFolder;
  end;

  /// <summary>run_reports_text.ps1's two-way catalog guard: the Reports menu ids (REPORT_QUESTIONS, the program's --ids) equal the
  /// Question ValidateSet of charts\src\New-DiagramArtifact.ps1.</summary>
  [TestFixture]
  [Category('t5cs4')]
  TDLT5cs4ReportCatalogGuardTests = class
  public
    [Test] procedure MenuIdsEqualTheBundlerValidateSet;
  end;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Classes
  , System.IOUtils
  , System.Character
  , System.RegularExpressions
  , Winapi.Windows
  , Winapi.ShellAPI
  , Vcl.Menus
  , DragLint.Plugin.ReportText
  , DragLint.Plugin.LogPaths
  , DLT.Paths
  , DLT.Temp
  ;

const
  CRLF = #13#10;
  TEST_DATE_Y = 2026;
  TEST_DATE_M = 10;
  TEST_DATE_D = 5;
  { opener + first sentence + closer: a block with findings has more }
  MIN_BLOCK_LINES = 3;
  { enough words to need several wrapped lines }
  FILLER_WORDS = 80;
  { a token longer than two whole lines, so it must be cut }
  LONG_TOKEN_LEN = 250;
  LONG_TOKEN_PROBE = 40;

function TestDate: TDateTime;
begin
  Result:= EncodeDate(TEST_DATE_Y, TEST_DATE_M, TEST_DATE_D);
end;

function SplitOut(const pText: string): TArray<string>;
var
  SL: TStringList;
begin
  SL:= TStringList.Create;
  try
    SL.Text:= pText;
    Result:= SL.ToStringArray;
  finally
    SL.Free;
  end;
end;

{ ---- catalog ---- }

procedure TDLT5cs4ReportCatalogTests.CatalogHasEveryQuestionOnce;
const
  { The ValidateSet of charts\src\New-DiagramArtifact.ps1, 2026-10-05 (+ implementors, 1.40). The
    runner (tests\plugin\run_reports_text.ps1) re-reads the ValidateSet itself
    and compares it two-way against `ReportTextTests --ids`, so a question added
    to the script without a menu item fails there even if this list is stale. }
  EXPECTED: array[0..REPORT_QUESTION_COUNT - 1] of string = (
    'butterfly', 'deps', 'who-calls', 'what-it-calls', 'who-writes', 'who-reads',
    'hierarchy', 'class-surface', 'event-wiring', 'touches-tables', 'lifecycle',
    'cycles', 'wiring', 'effects', 'architecture', 'protocol-trace',
    'crosses-boundary', 'shown-where', 'change-impact', 'tested-by',
    'exception-paths', 'consumers', 'feeds-from', 'lands-where', 'round-trip',
    'path', 'implementors',
    'value-origin', 'value-use', 'class-diagram', 'sequence', 'control-flow',
    'sent-not-handled', 'dependency-matrix', 'main-sequence',
    'architecture-delta', 'risk', 'hotspots', 'change-coupling',
    'container-map', 'field-journey', 'table-relations', 'form-data-map',
    'findings-map', 'thread-map', 'datamodule-map', 'knowledge-map');
var
  Q: TReportQuestion;
begin
  Assert.AreEqual(REPORT_QUESTION_COUNT, Length(REPORT_QUESTIONS));
  for var Id: string in EXPECTED do
  begin
    var N: Integer:= 0;
    for Q in REPORT_QUESTIONS do
      if Q.Id = Id then Inc(N);
    Assert.AreEqual(1, N, 'question ' + Id);
  end;
end;

procedure TDLT5cs4ReportCatalogTests.CaptionsAreMenuSafe;
var
  Q: TReportQuestion;
begin
  for Q in REPORT_QUESTIONS do
  begin
    Assert.IsTrue(EndsStr('...', Q.Caption), Q.Id + ': caption ends with ...');
    Assert.AreEqual(0, Pos('&', Q.Caption), Q.Id + ': no accelerator ampersand');
    Assert.AreNotEqual(Q.Id + '...', Q.Caption, Q.Id + ': a human phrase, not the id');
  end;
end;

procedure TDLT5cs4ReportCatalogTests.EveryKindHasAGroupCaption;
begin
  for var K: TReportTargetKind:= Low(TReportTargetKind) to High(TReportTargetKind) do
    Assert.IsTrue(ReportGroupCaption(K) <> '', 'group caption');
end;

procedure TDLT5cs4ReportCatalogTests.FindByIdWorks;
var
  Q: TReportQuestion;
begin
  Assert.IsTrue(FindReportQuestion('round-trip', Q));
  Assert.AreEqual('Field round-trip (grid -> server -> SQL)...', Q.Caption);
  Assert.IsTrue(Q.Kind = rtkMember, 'round-trip is asked of a field or column');
  Assert.IsFalse(FindReportQuestion('no-such-question', Q));
end;

{ ---- formatter ---- }

const
  CHART_ANSWER =
    'BUNDLE C:\Temp\drag-lint-reports\who-writes-X' + CRLF +
    'INDEX C:\Projects\DB\ORM3\CLIENT\_D-RAG\Micronite2027.sqlite' + CRLF +
    'CHART who-writes Unit.TFoo.FBar -- 14 writers / 3 readers' + CRLF +
    '  TARGET Unit.TFoo.FBar @Unit.pas:99' + CRLF +
    '  TFoo.SendDelta @Unit.pas:3747 -- 4 write sites: 3747:5, 3753:7' + CRLF +
    '  TFoo.AddOperation @Unit.pas:4086 -- 2 write sites: 4086:3, 4097:5' + CRLF +
    '  ... +4 more ... not shown (-Cap 20; raise -Cap to see them)';

procedure TDLT5cs4ReportFormatterTests.BlockIsRemarksWithTripleSlashLines;
var
  Lines: TArray<string>;
begin
  Lines:= SplitOut(FormatReportAsDocInsight('who-writes', 'Unit.TFoo.FBar', TestDate, CHART_ANSWER));
  Assert.IsTrue(Length(Lines) > MIN_BLOCK_LINES, 'opener, first sentence, findings, closer');
  Assert.AreEqual('/// <remarks>', Lines[0]);
  Assert.AreEqual('/// </remarks>', Lines[High(Lines)]);
  for var L: string in Lines do
    Assert.IsTrue(StartsStr('///', L), 'every line is a /// line: ' + L);
end;

procedure TDLT5cs4ReportFormatterTests.FirstSentenceNamesQuestionTargetAndDate;
var
  Lines: TArray<string>;
begin
  Lines:= SplitOut(FormatReportAsDocInsight('who-writes', 'Unit.TFoo.FBar', TestDate, CHART_ANSWER));
  Assert.Contains(Lines[1], 'Who writes this field');
  Assert.Contains(Lines[1], 'who-writes');
  Assert.Contains(Lines[1] + Lines[2], 'Unit.TFoo.FBar');
  Assert.Contains(Lines[1] + Lines[2], '2026-10-05');
end;

procedure TDLT5cs4ReportFormatterTests.LongLinesAreWrapped;
var
  Answer: string;
  Text  : string;
begin
  Answer:= '  TFoo.Long @Unit.pas:1 -- ' + DupeString('word ', FILLER_WORDS) + StringOfChar('x', LONG_TOKEN_LEN);
  Text:= FormatReportAsDocInsight('who-calls', 'Unit.TFoo.Long', TestDate, Answer);
  for var L: string in SplitOut(Text) do
    Assert.IsTrue(Length(L) <= REPORT_DOC_MAX_LINE, Format('line of %d chars: %s', [Length(L), L]));
  Assert.Contains(Text, StringOfChar('x', LONG_TOKEN_PROBE), 'the long token is split, not dropped');
end;

procedure TDLT5cs4ReportFormatterTests.NonAsciiIsScrubbed;
var
  Text: string;
begin
  Text:= FormatReportAsDocInsight('who-calls', 'Unit.F', TestDate,
    '  A' + #$2014 + 'B ' + #$2192 + ' C' + #9 + 'caf' + #$00E9 + ' ' + #$2026 + ' ' + #$201C + 'q' + #$201D);
  for var C: Char in Text do
    Assert.IsTrue((C = #13) or (C = #10) or ((C >= ' ') and (C <= '~')),
                  Format('non-ASCII char U+%.4x survived', [Ord(C)]));
  Assert.Contains(Text, 'A--B');
  Assert.Contains(Text, '-> C');
  Assert.Contains(Text, '...');
  Assert.Contains(Text, '"q"');
end;

procedure TDLT5cs4ReportFormatterTests.NeverEmitsAutodocMarker;
var
  Text: string;
begin
  Text:= FormatReportAsDocInsight('who-calls', 'drag-lint:auto', TestDate,
    '  // drag-lint:auto @Unit.pas:1' + CRLF + '  DRAG-LINT:AUTO again' + CRLF + '  drag-lint:drag-lint:autoauto');
  Assert.AreEqual(0, Pos('DRAG-LINT:AUTO', UpperCase(Text)), Text);
end;

procedure TDLT5cs4ReportFormatterTests.MoreNotShownIsPreserved;
var
  Text: string;
begin
  Text:= FormatReportAsDocInsight('who-writes', 'Unit.TFoo.FBar', TestDate, CHART_ANSWER);
  Assert.Contains(Text, '+4 more');
  Assert.Contains(Text, 'not shown');
  Assert.Contains(Text, 'raise -Cap to see them');
end;

procedure TDLT5cs4ReportFormatterTests.EmptyAnswerSaysSo;
var
  Lines: TArray<string>;
  Text : string;
begin
  for var Answer: string in ['', 'BUNDLE C:\x' + CRLF + 'INDEX C:\y.sqlite' + CRLF] do
  begin
    Text:= FormatReportAsDocInsight('cycles', 'project', TestDate, Answer);
    Lines:= SplitOut(Text);
    Assert.AreEqual('/// <remarks>', Lines[0]);
    Assert.AreEqual('/// </remarks>', Lines[High(Lines)]);
    Assert.Contains(Text, 'no findings');
  end;
end;

procedure TDLT5cs4ReportFormatterTests.RowsRenderFileInParentheses;
var
  Text: string;
begin
  Text:= FormatReportAsDocInsight('who-writes', 'Unit.TFoo.FBar', TestDate, CHART_ANSWER);
  Assert.Contains(Text, 'TFoo.SendDelta (Unit.pas:3747) -- 4 write sites');
  Assert.Contains(Text, 'Unit.TFoo.FBar (Unit.pas:99)');
  Assert.AreEqual(0, Pos('@Unit.pas', Text), 'no @File anchors left');
  Assert.Contains(Text, '14 writers / 3 readers');
end;

procedure TDLT5cs4ReportFormatterTests.HeaderAndNoiseLinesAreDropped;
var
  Text: string;
begin
  Text:= FormatReportAsDocInsight('who-writes', 'Unit.TFoo.FBar', TestDate,
    'ask-report: note -- the engine reports no freshness for x; answering unchecked' + CRLF +
    'WARNING: something from a script' + CRLF + CHART_ANSWER);
  Assert.AreEqual(0, Pos('BUNDLE', Text));
  Assert.AreEqual(0, Pos('Micronite2027.sqlite', Text), 'INDEX header line dropped');
  Assert.AreEqual(0, Pos('ask-report', Text));
  Assert.AreEqual(0, Pos('WARNING', Text));
end;

procedure TDLT5cs4ReportFormatterTests.XmlSpecialCharsAreEscaped;
var
  Text: string;
begin
  Text:= FormatReportAsDocInsight('class-surface', 'Unit.TBox<T>', TestDate,
    '  Items: TList<T> & more @Unit.pas:5');
  Assert.Contains(Text, 'TList&lt;T> &amp; more');
  Assert.AreEqual(0, Pos('TList<T>', Text));
  Assert.Contains(Text, 'Unit.TBox&lt;T>');
end;

procedure TDLT5cs4ReportFormatterTests.RoundTripTraceStaysReadable;
const
  RT =
    'BUNDLE C:\Temp\r' + CRLF +
    'INDEX C:\a.sqlite' + CRLF +
    'INDEX C:\b.sqlite (server)' + CRLF +
    'TRACE OPERAT.NAME' + CRLF +
    '  TITLE "How OPERAT.NAME reaches frmBlueprint4.dxDBGrid1OperationVName and goes back"' + CRLF +
    '  INDEX Micronite2027 + MicroniteMW1Service + SQL AS OF 2026-09-28T22:19Z' + CRLF +
    '  REGENERATE drag-lint ask round-trip --target x' + CRLF +
    '  TIERS client -> pipe -> server -> database' + CRLF +
    '' + CRLF +
    'ANCHOR' + CRLF +
    '[01] BINDS dxDBGrid1OperationVName : TcxGridDBColumn ONTO Name @Blueprint4.dfm:4534 -- DataBinding.FieldName' + CRLF +
    '       VIA dxDBGrid1OperationV.DataController.DataSource = Blueprint4_Model.dsrOperation @Blueprint4.dfm:4497' + CRLF +
    '' + CRLF +
    'WRITE' + CRLF +
    '[10] FIRES FMTOperation.AfterPost -> DoAfterPostOperation [by name] @Blueprint4.ViewModel.pas:639 -- in Create';
var
  Lines: TArray<string>;
  Text : string;
begin
  Text:= FormatReportAsDocInsight('round-trip', 'frmBlueprint4.dxDBGrid1OperationVName', TestDate, RT);
  Lines:= SplitOut(Text);
  Assert.Contains(Text, 'TRACE OPERAT.NAME');
  Assert.Contains(Text, '/// ANCHOR');
  Assert.Contains(Text, '/// WRITE');
  Assert.Contains(Text, '[01] BINDS dxDBGrid1OperationVName');
  Assert.Contains(Text, '(Blueprint4.dfm:4534)');
  Assert.Contains(Text, 'Micronite2027 + MicroniteMW1Service + SQL AS OF', 'the trace''s own INDEX line is kept');
  Assert.Contains(Text, '///   VIA dxDBGrid1OperationV', 'a continuation line keeps a visible indent');
  Assert.AreEqual(0, Pos('REGENERATE', Text));
  Assert.AreEqual(0, Pos('C:\a.sqlite', Text));  // dl:ok hardcoded-absolute-path@7b38 -- synthetic test input: names no real location and reaches no filesystem call
  { paragraphs: the blank line before ANCHOR survives as an empty /// line }
  var SawBlankBeforeAnchor: Boolean:= False;
  for var I: Integer:= 1 to High(Lines) do
    if (Lines[I] = '/// ANCHOR') and (Lines[I - 1] = '///') then SawBlankBeforeAnchor:= True;
  Assert.IsTrue(SawBlankBeforeAnchor, 'paragraph break before ANCHOR');
end;

{ ---- report header lines (charts spec section 3) ---- }

const
  HDR_SENTENCE = 'Who writes this field (drag-lint report who-writes) for OPERAT.NAME, asked on 2026-10-10 14:32, engine 1.27.0.';
  HDR_SENTENCE_LINE1 = '/// Who writes this field (drag-lint report who-writes) for OPERAT.NAME, asked on 2026-10-10 14:32,';
  HDR_COMMAND = 'COMMAND who-writes -Target "OPERAT.NAME" -Project "C:\Projects\R&D Tools\A Rather Long Folder Name\Client Side\Micronite2027.dproj" -Depth 3 -Cap 20 -MaxRows 500';
  { the contract allows exactly this one line past the wrap width }
  HDR_COMMAND_MIN_LEN = 140;
  { the date the fixture expectations were written with (cases.txt) }
  FIXTURE_DATE_Y = 2026;
  FIXTURE_DATE_M = 10;
  FIXTURE_DATE_D = 6;
  FIXTURE_DIR = 'charts\fixtures\docinsight';
  FIXTURE_CASES = 'cases.txt';
  REPO_ROOT_ENV = 'DRAGLINT_REPO_ROOT';
  HEADER_FIXTURE = 'header-who-writes.answer.txt';
  { cases.txt columns: answer | question | target | expected }
  CASE_COLUMNS = 4;
  COL_ANSWER = 0;
  COL_QUESTION = 1;
  COL_TARGET = 2;
  COL_EXPECTED = 3;
  HEX_BASE = '$';

{ The fixture folder: the repo's charts\fixtures\docinsight (TDLPaths.Repo stands in for the
  runner's $DRAGLINT_REPO_ROOT). '' when not found. }
function FixtureDir: string;
begin
  Result:= TDLPaths.Repo(FIXTURE_DIR);
  if not TFile.Exists(TPath.Combine(Result, FIXTURE_CASES)) then
    Result:= '';
end;

(* cases.txt: '{U+XXXX}' in an answer file stands for that character (4 or 5 hex
  digits; above U+FFFF it becomes a surrogate pair, as [char]::ConvertFromUtf32
  makes it in the PowerShell port). *)
function ExpandCodePoints(const pText: string): string;
var
  SB  : TStringBuilder;
  Last: Integer;
begin
  SB:= TStringBuilder.Create;
  try
    Last:= 0;
    for var M: TMatch in TRegEx.Matches(pText, '\{U\+([0-9A-F]{4,5})\}') do
    begin
      SB.Append(Copy(pText, Last + 1, M.Index - 1 - Last));
      SB.Append(Char.ConvertFromUtf32(StrToInt(HEX_BASE + M.Groups[1].Value)));
      Last:= M.Index - 1 + M.Length;
    end;
    SB.Append(Copy(pText, Last + 1, MaxInt));
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

{ Formats one cases.txt row and compares it with its expected file byte for byte.
  pOnlyAnswer: the answer file to run; '' runs every row except the header one. }
procedure CheckFixtureRows(const pOnlyAnswer: string);
begin
  var Dir: string:= FixtureDir;
  if Dir = '' then Assert.Fail('fixture folder ' + FIXTURE_DIR + ' not found (set ' + REPO_ROOT_ENV + ')');
  var Ran: Integer:= 0;
  for var Row: string in TFile.ReadAllLines(TPath.Combine(Dir, FIXTURE_CASES), TEncoding.ASCII) do
  begin
    if (Trim(Row) = '') or StartsStr('#', Row) then Continue;
    var C: TArray<string>:= Row.Split(['|']);
    if Length(C) <> CASE_COLUMNS then Assert.Fail('bad cases.txt row: ' + Row);
    if pOnlyAnswer = '' then
    begin
      if SameText(C[COL_ANSWER], HEADER_FIXTURE) then Continue;
    end
    else if not SameText(C[COL_ANSWER], pOnlyAnswer) then Continue;
    var Answer: string:= ExpandCodePoints(TFile.ReadAllText(TPath.Combine(Dir, C[COL_ANSWER]), TEncoding.ASCII));
    var Expected: string:= TFile.ReadAllText(TPath.Combine(Dir, C[COL_EXPECTED]), TEncoding.ASCII);
    var Actual: string:= FormatReportAsDocInsight(C[COL_QUESTION], C[COL_TARGET],
      EncodeDate(FIXTURE_DATE_Y, FIXTURE_DATE_M, FIXTURE_DATE_D), Answer);
    Assert.AreEqual(Expected, Actual, C[COL_EXPECTED]);
    Inc(Ran);
  end;
  Assert.IsTrue(Ran > 0, 'no cases.txt row matched ' + pOnlyAnswer);
end;

procedure TDLT5cs4ReportFormatterTests.HeaderSentenceFromAnswerIsUsed;
var
  Lines: TArray<string>;
  Text : string;
begin
  Text:= FormatReportAsDocInsight('who-writes', 'OPERAT.NAME', TestDate,
    HDR_SENTENCE + CRLF + HDR_COMMAND + CRLF + CHART_ANSWER);
  Lines:= SplitOut(Text);
  Assert.AreEqual(HDR_SENTENCE_LINE1, Lines[1]);
  Assert.AreEqual('///   engine 1.27.0.', Lines[2]);
  Assert.AreEqual(0, Pos('asked on 2026-10-05', Text), 'the composed sentence is not added as well');
  Assert.Contains(Text, 'Totals: 14 writers / 3 readers.', 'the body still follows');
end;

procedure TDLT5cs4ReportFormatterTests.CommandLineIsEmittedUnwrappedAndEscaped;
var
  Lines   : TArray<string>;
  Commands: Integer;
begin
  Assert.IsTrue(Length(HDR_COMMAND) >= HDR_COMMAND_MIN_LEN, 'the fixture command is long enough to need wrapping');
  Lines:= SplitOut(FormatReportAsDocInsight('who-writes', 'OPERAT.NAME', TestDate,
    HDR_SENTENCE + CRLF + HDR_COMMAND + CRLF + CHART_ANSWER));
  Commands:= 0;
  for var L: string in Lines do
  begin
    if StartsStr('/// COMMAND ', L) then
    begin
      Inc(Commands);
      Assert.AreEqual('/// ' + StringReplace(HDR_COMMAND, '&', '&amp;', [rfReplaceAll]), L);
      Assert.IsTrue(Length(L) > REPORT_DOC_MAX_LINE, 'the COMMAND line is never wrapped');
    end;
    Assert.IsFalse(StartsStr('///   -', L), 'no wrapped COMMAND continuation: ' + L);
  end;
  Assert.AreEqual(1, Commands, 'exactly one COMMAND line');
end;

procedure TDLT5cs4ReportFormatterTests.LegacyAnswerIsUnchanged;
begin
  { every pre-header fixture (chart-who-writes, the two empty cases, round-trip):
    an answer without the header lines is formatted exactly as before }
  CheckFixtureRows('');
end;

procedure TDLT5cs4ReportFormatterTests.HeaderFixtureMatchesPowerShellPort;
begin
  { the header fixture the deleted PowerShell port (Report.DocInsight.ps1) was also held to }
  CheckFixtureRows(HEADER_FIXTURE);
end;

{ ---- glue ---- }
procedure TDLT5cs4ReportGlueTests.TypeAtResolvedIsRead;
const
  OUT_JSON =
    '{"file":"C:/Projects/DB/ORM3/CLIENT/Blueprint4.pas","line":414,"col":10,' +
    '"token":"dxDBGrid1OperationVName","containing":"Blueprint4.TfrmBlueprint4.dxDBGrid1OperationVName",' +
    '"resolved":"Blueprint4.TfrmBlueprint4.dxDBGrid1OperationVName","signature":"TcxGridDBColumn",' +
    '"note":"","owner_type_fallback":false}(loaded defaults from C:\Projects\.drag-lint.json)';
begin
  Assert.AreEqual('Blueprint4.TfrmBlueprint4.dxDBGrid1OperationVName', ParseTypeAtResolved(OUT_JSON));
  Assert.AreEqual('A.B', ParseTypeAtResolved('drag-lint: note: stale' + CRLF + '{"resolved":"A.B"}'));
end;

procedure TDLT5cs4ReportGlueTests.TypeAtGarbageGivesEmpty;
begin
  Assert.AreEqual('', ParseTypeAtResolved(''));
  Assert.AreEqual('', ParseTypeAtResolved('ERROR: no index'));
  Assert.AreEqual('', ParseTypeAtResolved('{"token":"x","resolved":""}'));
  Assert.AreEqual('', ParseTypeAtResolved('{not json'));
end;

procedure TDLT5cs4ReportGlueTests.DfmRootObjectIsParsed;
var
  N, C: string;
begin
  Assert.IsTrue(ParseDfmRootObject('object frmBlueprint4: TfrmBlueprint4', N, C));
  Assert.AreEqual('frmBlueprint4', N);
  Assert.AreEqual('TfrmBlueprint4', C);
  Assert.IsTrue(ParseDfmRootObject('  inherited frmChild : TfrmChild', N, C));
  Assert.AreEqual('frmChild', N);
  Assert.IsFalse(ParseDfmRootObject('TPF0'#0'binary', N, C));
  Assert.IsFalse(ParseDfmRootObject('', N, C));
end;

procedure TDLT5cs4ReportGlueTests.FormControlTargetUsesInstanceName;
begin
  Assert.AreEqual('frmBlueprint4.dxDBGrid1OperationVName',
    FormControlTarget('Blueprint4.TfrmBlueprint4.dxDBGrid1OperationVName', 'frmBlueprint4', 'TfrmBlueprint4'));
  Assert.AreEqual('frmX.Edit1',
    FormControlTarget('My.Dotted.Unit.TfrmX.Edit1', 'frmX', 'tfrmx'), 'class compare ignores case');
end;

procedure TDLT5cs4ReportGlueTests.FormControlTargetLeavesOthersAlone;
begin
  { an ORM property: the class is not the form's root class }
  Assert.AreEqual('uCAUSFAIL.TmcCAUSFAIL.REASON',
    FormControlTarget('uCAUSFAIL.TmcCAUSFAIL.REASON', 'frmCausFail', 'TfrmCausFail'));
  { already an instance target }
  Assert.AreEqual('frmBlueprint4.dxDBGrid1OperationVName',
    FormControlTarget('frmBlueprint4.dxDBGrid1OperationVName', 'frmBlueprint4', 'TfrmBlueprint4'));
  { no DFM root known }
  Assert.AreEqual('U.TfrmA.Edit1', FormControlTarget('U.TfrmA.Edit1', '', ''));
end;

procedure TDLT5cs4ReportGlueTests.UnitNameOfMemberQName;
begin
  Assert.AreEqual('Blueprint4', QNameUnitName('Blueprint4.TfrmBlueprint4.dxDBGrid1OperationVName'));
  Assert.AreEqual('My.Dotted.Unit', QNameUnitName('My.Dotted.Unit.TfrmX.Edit1'));
  Assert.AreEqual('', QNameUnitName('frmX.Edit1'), 'an instance target names no unit');
  Assert.AreEqual('', QNameUnitName(''));
end;

procedure TDLT5cs4ReportGlueTests.OnlyControlQuestionsConvert;
begin
  Assert.IsTrue(QuestionTakesFormControl('feeds-from'));
  Assert.IsTrue(QuestionTakesFormControl('lands-where'));
  Assert.IsTrue(QuestionTakesFormControl('round-trip'));
  Assert.IsFalse(QuestionTakesFormControl('who-writes'));
  Assert.IsFalse(QuestionTakesFormControl('butterfly'));
end;

procedure TDLT5cs4ReportGlueTests.TargetValidation;
begin
  Assert.IsTrue(IsValidReportTarget('Unit.TFoo.Bar'));
  Assert.IsFalse(IsValidReportTarget(''));
  Assert.IsFalse(IsValidReportTarget('   '));
  Assert.IsFalse(IsValidReportTarget('Unit."Bad'));
end;

procedure TDLT5cs4ReportGlueTests.CmdLineCarriesEveryArgument;
var
  Cmd: string;
begin
  Cmd:= BuildAskCmdLine('C:\E\drag-lint.exe', 'who-writes', 'Unit.TFoo.FBar', 'C:\P\Unit.pas');  // dl:ok hardcoded-absolute-path@1a5e -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  { the engine's own verb: no pwsh, no Ask-Report.ps1 to find }
  Assert.IsTrue(StartsStr('"C:\E\drag-lint.exe" ask who-writes', Cmd), Cmd);
  Assert.Contains(Cmd, '--target "Unit.TFoo.FBar"');
  Assert.Contains(Cmd, '--in "C:\P\Unit.pas"');
  Assert.Contains(Cmd, ' --open');
  Assert.AreEqual(0, Pos('pwsh', Cmd), Cmd);
  { the menu wraps the answer in its own DocInsight block, so the verb must
    answer plain or the block is wrapped twice }
  Assert.Contains(Cmd, ' --plain');
end;

procedure TDLT5cs4ReportGlueTests.CmdLineCarriesToOnlyWhenGiven;
var
  Cmd: string;
begin
  Cmd:= BuildAskCmdLine('e.exe', 'path', 'U.TA.Run', 'U.pas', 'U.TB.Stop');
  Assert.Contains(Cmd, '--target "U.TA.Run"');
  Assert.Contains(Cmd, '--to "U.TB.Stop"');
  Cmd:= BuildAskCmdLine('e.exe', 'who-calls', 'U.TA.Run', 'U.pas');
  Assert.AreEqual(0, Pos('--to ', Cmd), Cmd);
end;

procedure TDLT5cs4ReportGlueTests.CmdLineOmitsOpenForTheChartPanel;
var
  Cmd: string;
begin
  { 1.60 CHARTFRAME: the drag-lint Chart panel shows the bundle itself, so the browser must not open too }
  Cmd:= BuildAskCmdLine('e.exe', 'butterfly', 'U.TA.Run', 'U.pas', '', False);
  Assert.AreEqual(0, Pos('--open', Cmd), Cmd);
  Assert.Contains(Cmd, ' --plain', 'still the plain answer: the panel reads its BUNDLE line');
  Cmd:= BuildAskCmdLine('e.exe', 'butterfly', 'U.TA.Run', 'U.pas', '', True);
  Assert.Contains(Cmd, ' --open', 'positive control: the browser path keeps --open');
end;procedure TDLT5cs4ReportGlueTests.OnlyPathTakesSecondRoutine;
begin
  Assert.IsTrue(QuestionTakesSecondRoutine('path'));
  Assert.IsFalse(QuestionTakesSecondRoutine('who-calls'));
  Assert.IsFalse(QuestionTakesSecondRoutine('butterfly'));
end;

procedure TDLT5cs4ReportGlueTests.ReasonStripsPrefix;
begin
  Assert.AreEqual('lands-where: X is on TfrmBlueprint4 -- not an ORM object property.',
    AskReportReason('ask-report: lands-where: X is on TfrmBlueprint4 -- not an ORM object property.' + CRLF));
  Assert.AreEqual('plain text', AskReportReason('  plain text  '));
end;

procedure TDLT5cs4ReportGlueTests.CmdLineEscapesEmbeddedQuote;
begin
  { an embedded quote is escaped as \" (CommandLineToArgvW), never left to close the argument;
    a path with spaces stays one quoted argument }
  Assert.AreEqual('"C:\Program Files\dl\drag-lint.exe" ask who-calls --target "U.T\"A.Run" --in "C:\My Dir\U.pas" --plain --open',
    BuildAskCmdLine('C:\Program Files\dl\drag-lint.exe', 'who-calls', 'U.T"A.Run', 'C:\My Dir\U.pas'));  // dl:ok hardcoded-absolute-path@263c -- REVIEWED 2026-10-14: synthetic command-line text for the quoting test; never reaches the filesystem
end;

procedure TDLT5cs4ReportGlueTests.CmdLineEscapesTrailingBackslash;
begin
  { a trailing backslash is doubled, or it would escape the closing quote }
  Assert.AreEqual('"e.exe" ask path --target "U.TA.Run" --to "U.TB\\" --in "C:\My Dir\\" --plain --open',
    BuildAskCmdLine('e.exe', 'path', 'U.TA.Run', 'C:\My Dir\', 'U.TB\'));  // dl:ok hardcoded-absolute-path@639f -- REVIEWED 2026-10-14: synthetic command-line text for the quoting test; never reaches the filesystem
end;

{ the arguments CreateProcess hands the engine, split the way the RTL's ParamStr does }
function SplitCmdLine(const pCmdLine: string): TArray<string>;
var
  Count: Integer;
begin
  var Argv:= CommandLineToArgvW(PChar(pCmdLine), Count);
  try
    SetLength(Result, Count);
    for var I:= 0 to Count - 1 do
      Result[I]:= PPCharArray(Argv)^[I];
  finally
    LocalFree(HLOCAL(Argv));
  end;
end;

procedure TDLT5cs4ReportGlueTests.CmdLineSplitsBackToTheValues;
begin
  var Args:= SplitCmdLine(BuildAskCmdLine('C:\Program Files\dl\drag-lint.exe', 'path', 'U.T"A.Run', 'C:\My Dir\', 'B\"x\'));  // dl:ok hardcoded-absolute-path@c362 -- REVIEWED 2026-10-14: synthetic command-line text for the quoting test; never reaches the filesystem
  Assert.AreEqual('C:\Program Files\dl\drag-lint.exe|ask|path|--target|U.T"A.Run|--to|B\"x\|--in|C:\My Dir\|--plain|--open',  // dl:ok hardcoded-absolute-path@868d -- REVIEWED 2026-10-14: synthetic command-line text for the quoting test; never reaches the filesystem
    string.Join('|', Args));
end;

procedure TDLT5cs4ReportGlueTests.OldEngineWithoutAskIsNamed;
begin
  { an engine older than `ask` prints this line and then its whole help banner, exit 2 }
  Assert.AreEqual('The drag-lint engine is too old for the Reports menu (no "ask" command) -- update the engine.',
    AskEngineTooOldMessage(2, 'ERROR: unknown command: ask' + CRLF + 'drag-lint 1.20.0-alpha' + CRLF +
      'Usage: drag-lint <command> [options]' + CRLF + '  index   ...' + CRLF));
end;

procedure TDLT5cs4ReportGlueTests.OtherSetupFailuresAreNotAnOldEngine;
begin
  Assert.AreEqual('', AskEngineTooOldMessage(2, 'ask-report: index not found: C:\X\_D-RAG\X.sqlite' + CRLF));
  Assert.AreEqual('', AskEngineTooOldMessage(1, 'ERROR: unknown command: ask' + CRLF), 'exit 1 is a refusal, not setup');
  Assert.AreEqual('', AskEngineTooOldMessage(2, 'ERROR: unknown command: frobnicate' + CRLF), 'another verb is not ask');
end;
const
  STALE_ERR =
    'ask-report: stale index -- the answer would be short or wrong. Reindex incrementally, then ask again:' + CRLF +
    '  C:\Projects\DB\ORM3\CLIENT\_D-RAG\Micronite2027.sqlite: 3 file(s) changed since it was indexed' + CRLF +
    '    & ''C:\E\drag-lint.exe'' index --project ''C:\Projects\DB\ORM3\CLIENT\Micronite2027.dproj'' --db ''C:\Projects\DB\ORM3\CLIENT\_D-RAG\Micronite2027.sqlite''' + CRLF +
    '  C:\Projects\DB\SQL\drag-lint-sql.sqlite: 1 file(s) changed since it was indexed' + CRLF +
    '    & ''C:\E\drag-lint.exe'' index --all --only SQL' + CRLF;

procedure TDLT5cs4ReportGlueTests.ReindexCommandsAreParsed;
var
  Cmds: TArray<TReindexCommand>;
begin
  Cmds:= ParseReindexCommands(STALE_ERR);
  Assert.AreEqual(2, Integer(Length(Cmds)));
  Assert.IsTrue(Cmds[0].Kind = rikProject);
  Assert.AreEqual('C:\Projects\DB\ORM3\CLIENT\Micronite2027.dproj', Cmds[0].ProjectFile);  // dl:ok hardcoded-absolute-path@cd1a -- synthetic test input: names no real location and reaches no filesystem call
  Assert.AreEqual('C:\Projects\DB\ORM3\CLIENT\_D-RAG\Micronite2027.sqlite', Cmds[0].Db);  // dl:ok hardcoded-absolute-path@9464 -- synthetic test input: names no real location and reaches no filesystem call
  Assert.IsTrue(Cmds[1].Kind = rikSection);
  Assert.AreEqual('SQL', Cmds[1].Section);
end;

procedure TDLT5cs4ReportGlueTests.FolderTargetIndexIsNeverAccepted;
begin
  Assert.AreEqual(0, Integer(Length(ParseReindexCommands(
    '    & ''C:\E\drag-lint.exe'' index ''C:\Projects\DB\ORM3\CLIENT'' --db ''C:\x.sqlite'''))));
  Assert.AreEqual(0, Integer(Length(ParseReindexCommands(
    '    & ''C:\E\drag-lint.exe'' index --project ''C:\P\A.dproj'' --db ''C:\x.sqlite'' --rebuild'))),
    'a rebuild is not the incremental job');
  Assert.AreEqual(0, Integer(Length(ParseReindexCommands(''))));
end;

{ ---- TDLT5cs4ReportClickTests ---- }

const
  ROUND_TRIP_ID = 'round-trip';
  { what an IDE-side owner could leave in a TMenuItem.Tag: a pointer-sized value }
  FOREIGN_TAG = $7FFF0000;

function IndexOfQuestion(const pId: string): Integer;
begin
  for var I: Integer:= Low(REPORT_QUESTIONS) to High(REPORT_QUESTIONS) do
    if REPORT_QUESTIONS[I].Id = pId then Exit(I);
  Result:= -1;
end;

procedure TDLT5cs4ReportClickTests.NonMenuSenderStillAsksTheBoundQuestion;
var
  Sender : TObject;
  Q      : TReportQuestion;
  Problem: string;
begin
  Sender:= TObject.Create; { e.g. an action-bar client item, not a TMenuItem }
  try
    Assert.IsTrue(ReportClickQuestion(Sender, IndexOfQuestion(ROUND_TRIP_ID), Q, Problem), Problem);
    Assert.AreEqual(ROUND_TRIP_ID, Q.Id);
    Assert.AreEqual('', Problem);
  finally
    Sender.Free;
  end;
end;

procedure TDLT5cs4ReportClickTests.OverwrittenTagStillAsksTheBoundQuestion;
var
  Item   : TMenuItem;
  Q      : TReportQuestion;
  Problem: string;
begin
  Item:= TMenuItem.Create(nil);
  try
    Item.Tag:= FOREIGN_TAG;
    Assert.IsTrue(ReportClickQuestion(Item, IndexOfQuestion(ROUND_TRIP_ID), Q, Problem), Problem);
    Assert.AreEqual(ROUND_TRIP_ID, Q.Id);
    Item.Tag:= 0; { a Tag reset to 0 must not turn every item into the first question }
    Assert.IsTrue(ReportClickQuestion(Item, IndexOfQuestion(ROUND_TRIP_ID), Q, Problem), Problem);
    Assert.AreEqual(ROUND_TRIP_ID, Q.Id);
  finally
    Item.Free;
  end;
end;

procedure TDLT5cs4ReportClickTests.EveryCatalogIndexResolves;
var
  Q      : TReportQuestion;
  Problem: string;
begin
  for var I: Integer:= Low(REPORT_QUESTIONS) to High(REPORT_QUESTIONS) do
  begin
    Assert.IsTrue(ReportClickQuestion(nil, I, Q, Problem), Format('index %d: %s', [I, Problem]));
    Assert.AreEqual(REPORT_QUESTIONS[I].Id, Q.Id);
  end;
end;

procedure TDLT5cs4ReportClickTests.OutOfRangeIndexSaysWhy;
var
  Q      : TReportQuestion;
  Problem: string;
begin
  Assert.IsFalse(ReportClickQuestion(nil, Low(REPORT_QUESTIONS) - 1, Q, Problem));
  Assert.IsTrue(Problem <> '', 'a refused click must say why');
  Assert.IsFalse(ReportClickQuestion(nil, High(REPORT_QUESTIONS) + 1, Q, Problem));
  Assert.IsTrue(Problem <> '', 'a refused click must say why');
end;

const
  LOG_NAME = 'drag-lint-plugin.log';
  LOCAL_ROOT = 'C:\Users\U\AppData\Local';  // dl:ok hardcoded-absolute-path@bf05 -- synthetic test input: names no real location and reaches no filesystem call
  EXPECTED_LOG_PATH = 'C:\Users\U\AppData\Local\drag-lint\logs\drag-lint-plugin.log';  // dl:ok hardcoded-absolute-path@b959 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  BUNDLER = 'charts\src\New-DiagramArtifact.ps1';
  RX_QUESTION_SET = '\[ValidateSet\(([^)]*)\)\]\s*\[string\]\s*\$Question\b';
  RX_QUOTED = '''([^'']+)''';

procedure TDLT5cs4LogPathTests.LogPathIsUnderLocalAppDataLogs;
begin
  Assert.AreEqual(EXPECTED_LOG_PATH, PluginLogPathIn(LOCAL_ROOT, LOG_NAME));
end;

procedure TDLT5cs4LogPathTests.LogPathToleratesTrailingBackslash;
begin
  Assert.AreEqual(EXPECTED_LOG_PATH, PluginLogPathIn(LOCAL_ROOT + '\', LOG_NAME));
end;

procedure TDLT5cs4LogPathTests.LogPathCreatesTheLogsFolder;
begin
  var Path: string:= PluginLogPath(LOG_NAME);
  Assert.StartsWith(TDLTemp.Run.Root, Path, 'a test run logs into its own folder');
  Assert.IsTrue(TDirectory.Exists(ExtractFilePath(Path)), 'logs folder created: ' + Path);
  RedirectPluginLogs('');
  try
    Assert.AreEqual(PluginLogPathIn(TPath.GetCachePath, LOG_NAME), PluginLogPath(LOG_NAME), 'without a redirection: under %LOCALAPPDATA%');
  finally
    RedirectPluginLogs(ExtractFilePath(Path));
  end;
end;

procedure TDLT5cs4ReportCatalogGuardTests.MenuIdsEqualTheBundlerValidateSet;
begin
  var Src: string:= TFile.ReadAllText(TDLPaths.Repo(BUNDLER));
  var M: TMatch:= TRegEx.Match(Src, RX_QUESTION_SET, [roIgnoreCase]);
  Assert.IsTrue(M.Success, 'no Question ValidateSet in ' + BUNDLER);
  var Valid: TStringList:= TStringList.Create;
  var Ids: TStringList:= TStringList.Create;
  try
    for var Q: TMatch in TRegEx.Matches(M.Groups[1].Value, RX_QUOTED) do
      Valid.Add(Q.Groups[1].Value);
    for var R: TReportQuestion in REPORT_QUESTIONS do
      Ids.Add(R.Id);
    // positive control: an empty side would make both comparisons below vacuous
    Assert.IsTrue((Ids.Count > 0) and (Valid.Count > 0),
      Format('catalog guard read nothing (menu ids=%d, ValidateSet=%d)', [Ids.Count, Valid.Count]));
    var NoMenu: string:= '';
    for var V: string in Valid do
      if Ids.IndexOf(V) < 0 then
        NoMenu:= NoMenu + ' ' + V;
    var Unknown: string:= '';
    for var I: string in Ids do
      if Valid.IndexOf(I) < 0 then
        Unknown:= Unknown + ' ' + I;
    Assert.AreEqual('', NoMenu, 'questions with no Reports menu item:' + NoMenu);
    Assert.AreEqual('', Unknown, 'menu items the script does not accept:' + Unknown);
  finally
    Ids.Free;
    Valid.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5cs4ReportCatalogTests);
  TDUnitX.RegisterTestFixture(TDLT5cs4ReportFormatterTests);
  TDUnitX.RegisterTestFixture(TDLT5cs4ReportGlueTests);
  TDUnitX.RegisterTestFixture(TDLT5cs4ReportClickTests);
  TDUnitX.RegisterTestFixture(TDLT5cs4LogPathTests);
  TDUnitX.RegisterTestFixture(TDLT5cs4ReportCatalogGuardTests);

end.
