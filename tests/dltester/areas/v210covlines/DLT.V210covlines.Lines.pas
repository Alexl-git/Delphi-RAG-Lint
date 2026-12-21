unit DLT.V210covlines.Lines;

/// <summary>`import-coverage`: line hits, sidecar schema 2, repeatable --in, binary and stale reports.</summary>
/// <remarks>The reports of the gap, twice-listed and outside-the-index tests are written by hand in the test, in the shape of
/// DelphiCodeCoverage 1.0.15 with -xml -xmllines (read from its source and from the real reports in tests\fixtures\v210importcov):
/// the tool itself is not installed on the build machine. The stale and schema-1 tests use a real report. Category v210covlines.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T4e7.Common;

type
  /// <summary>Line data of the `import-coverage` verb.</summary>
  [TestFixture]
  [Category('v210covlines')]
  TDLV210CovLinesTest = class
  strict private
    FFx: TT4e7Fx;
    procedure IndexSource;
    function Report(const pLineHits: string): string;
    function Import(const pReports: array of string): TC4Res;
    function SidecarRanges(const pIndex: Integer): string;
    function Sidecar: TJSONObject;
    function SidecarFileCount: Integer;
    class function ListCount(const pJson: TJSONValue; const pName: string): Integer; static;
    function RiskCsv: string;
  public
    /// <summary>Makes the scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Lines with gaps fold into ranges; a gap and a change of ran / did not run each end a range.</summary>
    [Test] procedure GapsFoldIntoRanges;
    /// <summary>A file listed twice in one report: a line is covered when either copy covers it.</summary>
    [Test] procedure FileListedTwiceMerges;
    /// <summary>A file that the index does not have is listed, and its lines are still stored.</summary>
    [Test] procedure FileOutsideIndexIsListed;
    /// <summary>Control: the same report without -xmllines says "no line data" and stores no lines.</summary>
    [Test] procedure ReportWithoutLinehitsSaysNoLineData;
    /// <summary>Two --in make one picture: a line is covered when either run covered it.</summary>
    [Test] procedure TwoReportsMakeOnePicture;
    /// <summary>A real report: line data of the real run, stored in a schema 2 sidecar.</summary>
    [Test] procedure RealReportStoresLines;
    /// <summary>A schema 1 sidecar still feeds `ask risk` and reads as "no line data".</summary>
    [Test] procedure SchemaOneStillReads;
    /// <summary>The binary report is refused with one sentence naming -xml -xmllines; no sidecar is written.</summary>
    [Test] procedure BinaryReportIsRefused;
    /// <summary>A source written after the report: "coverage older than the source"; control: a report written after the source.</summary>
    [Test] procedure StaleSourceIsNamed;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.Paths;

const
  FIXTURES = 'tests\fixtures\v210importcov\';
  UNIT_FILE = 'DragLint.Plugin.BookmarksCore.pas';
  EXIT_REFUSED = 2;
  TEXT_REPORT =
    '<?xml version="1.0" encoding="Windows-1252" standalone="no"?>' + #13#10 +
    '<report><data><all name="all classes"><package name="P"><srcfile name="%s">' + #13#10 +
    '<class name="TNobody"><method name="Nothing"><coverage type="line, %%" value="50%%   (1/2)"/></method></class>' + #13#10 +
    '</srcfile></package></all>%s</data></report>' + #13#10;

procedure TDLV210CovLinesTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v210covlines');
end;

procedure TDLV210CovLinesTest.TearDown;
begin
  FFx.Free;
end;

procedure TDLV210CovLinesTest.IndexSource;
begin
  for var Source: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURES + 'dotted')) do
    FFx.Put('src\' + TPath.GetFileName(Source), TFile.ReadAllText(Source));
  Assert.AreEqual(0, FFx.Run(['index', FFx.P('src'), '--db', FFx.Db]).Code, 'index');
end;

{ A report in the shape of -xml -xmllines; pLineHits is the text between the linehits tags ('' = a report without them). }
function TDLV210CovLinesTest.Report(const pLineHits: string): string;
begin
  Result:= Format(TEXT_REPORT, [UNIT_FILE, if pLineHits = '' then '' else '<linehits>' + pLineHits + '</linehits>']);
end;

function TDLV210CovLinesTest.Import(const pReports: array of string): TC4Res;
begin
  var Args: TArray<string>:= ['import-coverage'];
  for var Name: string in pReports do
    Args:= Args + ['--in', Name];
  Args:= Args + ['--db', FFx.Db, '--json'];
  Result:= FFx.Run(Args);
  Assert.AreEqual(0, Result.Code, Result.Out);
  Assert.IsNotNull(Result.J, 'no JSON: ' + Result.Out);
end;

function TDLV210CovLinesTest.Sidecar: TJSONObject;
begin
  var Doc:= TJSONObject.ParseJSONValue(TFile.ReadAllText(FFx.Db + '.coverage.json'));
  Assert.IsNotNull(Doc, 'sidecar is JSON');
  Result:= Doc as TJSONObject;
end;

class function TDLV210CovLinesTest.ListCount(const pJson: TJSONValue; const pName: string): Integer;
begin
  var List:= (pJson as TJSONObject).GetValue(pName) as TJSONArray;
  Assert.IsNotNull(List, 'JSON field ' + pName);
  Result:= List.Count;
end;

function TDLV210CovLinesTest.SidecarFileCount: Integer;
begin
  var Root:= Sidecar;
  try
    Result:= (Root.GetValue('files') as TJSONArray).Count;
  finally
    Root.Free;
  end;
end;

{ The ranges of the pIndex-th file of the sidecar as "first-last:covered" items, e.g. "10-11:1 12-12:0". }
function TDLV210CovLinesTest.SidecarRanges(const pIndex: Integer): string;
begin
  var Root:= Sidecar;
  try
    var Files:= Root.GetValue('files') as TJSONArray;
    Assert.IsNotNull(Files, 'sidecar has files');
    Result:= '';
    var Ranges:= (Files.Items[pIndex] as TJSONObject).GetValue('ranges') as TJSONArray;
    for var R: TJSONValue in Ranges do
    begin
      var T:= R as TJSONArray;
      Result:= Result + Format('%d-%d:%d ', [T.Items[0].GetValue<Integer>, T.Items[1].GetValue<Integer>, T.Items[2].GetValue<Integer>]);
    end;
    Result:= Result.Trim;
  finally
    Root.Free;
  end;
end;

function TDLV210CovLinesTest.RiskCsv: string;
begin
  var R: TC4Res:= FFx.Run(['ask', 'risk', '--target', 'project', '--db', FFx.Db, '--plain', '--out-root', FFx.P('risk')]);
  Assert.AreEqual(0, R.Code, 'ask risk: ' + R.Out);
  var Found: TArray<string>:= TDirectory.GetFiles(FFx.P('risk'), 'risk.csv', TSearchOption.soAllDirectories);
  Assert.AreEqual(1, Integer(Length(Found)), 'risk.csv');
  Result:= TFile.ReadAllText(Found[0]);
  TDirectory.Delete(FFx.P('risk'), True);
end;

procedure TDLV210CovLinesTest.GapsFoldIntoRanges;
begin
  IndexSource;
  FFx.Put('a.xml', Report('<file name="' + UNIT_FILE + '">10=1;11=3;12=0;14=1;15=2;20=0;</file>'));
  var R: TC4Res:= Import([FFx.P('a.xml')]);
  Assert.IsTrue(R.J.GetValue<Boolean>('line_data', False), 'line_data');
  Assert.AreEqual(6, R.J.GetValue<Integer>('lines_counted', -1), 'counted');
  Assert.AreEqual(4, R.J.GetValue<Integer>('lines_covered', -1), 'covered');
  Assert.AreEqual('10-11:1 12-12:0 14-15:1 20-20:0', SidecarRanges(0));
end;

procedure TDLV210CovLinesTest.FileListedTwiceMerges;
begin
  IndexSource;
  FFx.Put('a.xml', Report('<file name="' + UNIT_FILE + '">10=0;11=1;</file><file name="' + UNIT_FILE + '">10=1;12=0;</file>'));
  var R: TC4Res:= Import([FFx.P('a.xml')]);
  Assert.AreEqual(1, R.J.GetValue<Integer>('line_files', -1), 'one file, not two');
  Assert.AreEqual('10-11:1 12-12:0', SidecarRanges(0));
end;

procedure TDLV210CovLinesTest.FileOutsideIndexIsListed;
begin
  IndexSource;
  FFx.Put('a.xml', Report('<file name="' + UNIT_FILE + '">10=1;</file><file name="Elsewhere.pas">3=1;4=0;</file>'));
  var R: TC4Res:= Import([FFx.P('a.xml')]);
  Assert.AreEqual(2, R.J.GetValue<Integer>('line_files', -1), 'both files kept');
  Assert.Contains(R.Out, 'Elsewhere.pas');
  Assert.AreEqual(1, ListCount(R.J, 'line_files_not_in_index'), 'only the file the index lacks');
  Assert.AreEqual('3-3:1 4-4:0', SidecarRanges(1), 'Elsewhere.pas sorts second');
end;

procedure TDLV210CovLinesTest.ReportWithoutLinehitsSaysNoLineData;
begin
  IndexSource;
  FFx.Put('a.xml', Report(''));
  var R: TC4Res:= Import([FFx.P('a.xml')]);
  Assert.IsFalse(R.J.GetValue<Boolean>('line_data', True), 'line_data');
  Assert.Contains(R.J.GetValue<string>('line_note', ''), 'no line data');
  Assert.Contains(R.J.GetValue<string>('line_note', ''), '-xmllines');
  Assert.AreEqual(0, SidecarFileCount, 'no lines stored');
  var T: TC4Res:= FFx.Run(['import-coverage', '--in', FFx.P('a.xml'), '--db', FFx.Db]);
  Assert.Contains(T.Out, 'no line data');
end;

procedure TDLV210CovLinesTest.TwoReportsMakeOnePicture;
begin
  IndexSource;
  FFx.Put('a.xml', Report('<file name="' + UNIT_FILE + '">10=1;11=0;</file>'));
  FFx.Put('b.xml', Report('<file name="' + UNIT_FILE + '">11=2;12=0;</file>'));
  var R: TC4Res:= Import([FFx.P('a.xml'), FFx.P('b.xml')]);
  Assert.AreEqual(2, R.J.GetValue<Integer>('records', -1), 'both reports counted');
  Assert.AreEqual('10-11:1 12-12:0', SidecarRanges(0));
  Assert.AreEqual(EXIT_REFUSED, FFx.Run(['import-coverage', '--in', FFx.P('a.xml'), '--in', FFx.P('missing.xml'), '--db', FFx.Db]).Code, 'a missing second report is refused');
end;

procedure TDLV210CovLinesTest.RealReportStoresLines;
begin
  IndexSource;
  var R: TC4Res:= Import([TDLPaths.Repo(FIXTURES + 'dotted-win64-low.xml')]);
  Assert.IsTrue(R.J.GetValue<Boolean>('line_data', False), 'the real report has linehits');
  Assert.IsTrue(R.J.GetValue<Integer>('lines_counted', 0) > 0, 'counted');
  Assert.IsTrue(R.J.GetValue<Integer>('lines_covered', 0) <= R.J.GetValue<Integer>('lines_counted', 0), 'covered <= counted');
  Assert.AreEqual(0, ListCount(R.J, 'line_files_not_in_index'), 'its file is indexed');
  var Root:= Sidecar;
  try
    Assert.AreEqual('coverage/2', Root.GetValue<string>('schema', ''));
  finally
    Root.Free;
  end;
end;

procedure TDLV210CovLinesTest.SchemaOneStillReads;
begin
  IndexSource;
  Import([TDLPaths.Repo(FIXTURES + 'dotted-win64-low.xml')]);
  var Two: string:= RiskCsv;
  var Root:= Sidecar;
  var Old: string;
  try
    Root.RemovePair('files').Free;
    Root.RemovePair('report_time').Free;
    Root.RemovePair('index_time').Free;
    Root.RemovePair('schema').Free;
    Root.AddPair('schema', 'coverage/1');
    Old:= Root.ToJSON;
  finally
    Root.Free;
  end;
  TFile.WriteAllText(FFx.Db + '.coverage.json', Old);
  Assert.AreEqual(Two, RiskCsv, 'a schema 1 sidecar gives the same risk table');
  Assert.Contains(Two, ',true,');
end;

procedure TDLV210CovLinesTest.BinaryReportIsRefused;
begin
  IndexSource;
  var R: TC4Res:= FFx.Run(['import-coverage', '--in', TDLPaths.Repo(FIXTURES + 'sample-win32.es'), '--db', FFx.Db]);
  Assert.AreEqual(EXIT_REFUSED, R.Code, R.Out);
  Assert.Contains(R.Out, 'binary');
  Assert.Contains(R.Out, '-xml -xmllines');
  Assert.IsFalse(TFile.Exists(FFx.Db + '.coverage.json'), 'a refused report writes no sidecar');
end;

procedure TDLV210CovLinesTest.StaleSourceIsNamed;
begin
  IndexSource;
  var Old: string:= FFx.P('old.xml');
  var Fresh: string:= FFx.P('fresh.xml');
  TFile.Copy(TDLPaths.Repo(FIXTURES + 'dotted-win64-low.xml'), Old);
  TFile.Copy(TDLPaths.Repo(FIXTURES + 'dotted-win64-low.xml'), Fresh);
  TFile.SetLastWriteTime(Old, EncodeDate(2001, 1, 1));
  TFile.SetLastWriteTime(Fresh, Now + 1);
  var R: TC4Res:= Import([Old]);
  Assert.AreEqual(1, ListCount(R.J, 'stale_files'), 'older than the source');
  var T: TC4Res:= FFx.Run(['import-coverage', '--in', Old, '--db', FFx.Db]);
  Assert.Contains(T.Out, 'coverage older than the source: ' + UNIT_FILE);
  var C: TC4Res:= Import([Fresh]);
  Assert.AreEqual(0, ListCount(C.J, 'stale_files'), 'control: written after the source');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210CovLinesTest);

end.
