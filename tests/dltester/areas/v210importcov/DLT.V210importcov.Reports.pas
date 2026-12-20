unit DLT.V210importcov.Reports;

/// <summary>`import-coverage` on reports that DelphiCodeCoverage 1.0.15 wrote for the sources beside them.</summary>
/// <remarks>The reports in tests\fixtures\v210importcov come from real runs; the sources are the programs that were run. Category v210importcov.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T4e7.Common;

type
  /// <summary>Matching, warning and messages of the `import-coverage` verb.</summary>
  [TestFixture]
  [Category('v210importcov')]
  TDLV210ImportCoverageTest = class
  strict private
    FFx: TT4e7Fx;
    procedure IndexSource(const pFolder: string);
    function Import(const pReport: string): TC4Res;
    class function Counts(const pRun: TC4Res): string; static;
    function RiskCsv: string;
  public
    /// <summary>Makes the scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The report writes a plain routine as Foo.Foo; all 9 of a dotted unit match, its start code is unknown.</summary>
    [Test] procedure PlainRoutinesMatch;
    /// <summary>Methods, a nested routine and both instances of a generic class match; the anonymous methods and the main block are unknown.</summary>
    [Test] procedure GenericsAndNestedMatch;
    /// <summary>Overloads, two nested routines of one name, two generic classes of one name and an operator are unknown, each with its reason.</summary>
    [Test] procedure UncertainNamesAreUnknown;
    /// <summary>Two instances of one generic method give the routine the better figure, not the first one.</summary>
    [Test] procedure GenericInstancesKeepTheBestFigure;
    /// <summary>A routine the source no longer has, and a file the index does not have, stay unmatched.</summary>
    [Test] procedure MissingRoutineStaysUnmatched;
    /// <summary>A report in which nothing ran is imported with a warning that names the 64-bit load address and the switches.</summary>
    [Test] procedure NothingRanWarns;
    /// <summary>A report with covered lines, 32-bit or 64-bit at a low address, gives no warning.</summary>
    [Test] procedure CoveredReportDoesNotWarn;
    /// <summary>A report without units names the order of -ife and -u.</summary>
    [Test] procedure EmptyReportNamesTheSwitchOrder;
    /// <summary>The binary report and the help text: only text XML is named, never EMMA.</summary>
    [Test] procedure OnlyTextXmlIsNamed;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths;

const
  FIXTURES = 'tests\fixtures\v210importcov\';
  LOAD_ADDRESS_SWITCHES = '-K400000 --dynamic-base:off --high-entropy-va:off';
  EXIT_REFUSED = 2;

procedure TDLV210ImportCoverageTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v210importcov');
end;

procedure TDLV210ImportCoverageTest.TearDown;
begin
  FFx.Free;
end;

{ Copies the sources of one fixture program to src and indexes them. }
procedure TDLV210ImportCoverageTest.IndexSource(const pFolder: string);
begin
  for var Source: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURES + pFolder)) do
    FFx.Put('src\' + TPath.GetFileName(Source), TFile.ReadAllText(Source));
  Assert.AreEqual(0, FFx.Run(['index', FFx.P('src'), '--db', FFx.Db]).Code, 'index of ' + pFolder);
end;

function TDLV210ImportCoverageTest.Import(const pReport: string): TC4Res;
begin
  Result:= FFx.Run(['import-coverage', '--in', TDLPaths.Repo(FIXTURES + pReport), '--db', FFx.Db, '--json']);
  Assert.AreEqual(0, Result.Code, 'import of ' + pReport + ': ' + Result.Out);
  Assert.IsNotNull(Result.J, 'no JSON: ' + Result.Out);
end;

{ The counts of an import in one line; checks that the three kinds add up to the records. }
class function TDLV210ImportCoverageTest.Counts(const pRun: TC4Res): string;
begin
  var Matched: Integer:= pRun.J.GetValue<Integer>('matched', -1);
  var Unmatched: Integer:= pRun.J.GetValue<Integer>('unmatched_records', -1);
  var Unknown: Integer:= pRun.J.GetValue<Integer>('unknown_records', -1);
  Assert.AreEqual(pRun.J.GetValue<Integer>('records', -1), Matched + Unmatched + Unknown, 'the three counts add up to the records: ' + pRun.Out);
  Result:= Format('matched=%d unmatched=%d unknown=%d routines=%d without=%d', [Matched, Unmatched, Unknown,
    pRun.J.GetValue<Integer>('matched_routines', -1), pRun.J.GetValue<Integer>('indexed_routines_without_record', -1)]);
end;
{ The risk.csv that `ask risk` writes for the imported report. }
function TDLV210ImportCoverageTest.RiskCsv: string;
begin
  var R: TC4Res:= FFx.Run(['ask', 'risk', '--target', 'project', '--db', FFx.Db, '--plain', '--out-root', FFx.P('risk')]);
  Assert.AreEqual(0, R.Code, 'ask risk: ' + R.Out);
  var Found: TArray<string>:= TDirectory.GetFiles(FFx.P('risk'), 'risk.csv', TSearchOption.soAllDirectories);
  Assert.AreEqual(1, Integer(Length(Found)), 'risk.csv');
  Result:= TFile.ReadAllText(Found[0]);
end;

procedure TDLV210ImportCoverageTest.PlainRoutinesMatch;
begin
  IndexSource('dotted');
  var R: TC4Res:= Import('dotted-win64-low.xml');
  Assert.AreEqual('matched=9 unmatched=0 unknown=1 routines=9 without=0', Counts(R));
  Assert.Contains(R.Out, 'DragLint_Plugin_BookmarksCore.Initialization (');
end;

procedure TDLV210ImportCoverageTest.GenericsAndNestedMatch;
begin
  IndexSource('sample');
  var R: TC4Res:= Import('sample-win32.xml');
  { The routine without a record is AddInline: an inline routine has no code of its own in the report. }
  Assert.AreEqual('matched=15 unmatched=0 unknown=2 routines=12 without=1', Counts(R));
  Assert.Contains(R.Out, 'TCalc.UseAnon$ActRec. (anonymous');
  Assert.Contains(R.Out, 'CovTrial.Initialization (');
end;

procedure TDLV210ImportCoverageTest.UncertainNamesAreUnknown;
begin
  IndexSource('shapes');
  var R: TC4Res:= Import('shapes-win32.xml');
  Assert.AreEqual('matched=12 unmatched=0 unknown=13 routines=11 without=11', Counts(R));
  for var Name: string in ['TOuter.Over', 'Both.Both', 'Step.Step', 'TOuter.Create', 'TOuter.Create@', '{Cov.Shapes}TPair<System.string>.Pick'] do
    Assert.Contains(R.Out, Name + ' (2 indexed routines');
  Assert.Contains(R.Out, 'TMoney.&op_Addition (operator');
  Assert.DoesNotContain(R.Out, 'OnlyHere.OnlyHere', 'the only nested routine of its name');
  Assert.DoesNotContain(R.Out, 'Twice.Twice', 'a method named like its class');
end;

procedure TDLV210ImportCoverageTest.GenericInstancesKeepTheBestFigure;
begin
  IndexSource('shapes');
  Import('shapes-win32.xml');
  { 4 of 6 lines in TSole<Integer>.Pick, 6 of 6 in TSole<string>.Pick. }
  var Line: string:= '';
  for var Row: string in RiskCsv.Split([#10]) do
    if Row.Contains('TSole.Pick') then
      Line:= Row;
  Assert.IsTrue(Line.Contains(',1.000,true,') or Line.Contains(',1,true,'), 'TSole.Pick: ' + Line);
end;

procedure TDLV210ImportCoverageTest.MissingRoutineStaysUnmatched;
begin
  IndexSource('sample');
  var Source: string:= TFile.ReadAllText(FFx.P('src\CovSample.pas'));
  FFx.Put('src\CovSample.pas', Source.Replace('Never(', 'Gone(').Replace('Inner(', 'Other('));
  Assert.AreEqual(0, FFx.Run(['index', FFx.P('src'), '--db', FFx.Db]).Code, 'index again');
  var R: TC4Res:= Import('sample-win32.xml');
  Assert.AreEqual('matched=13 unmatched=2 unknown=2 routines=10 without=3', Counts(R));
  Assert.Contains(R.Out, 'CovSample.pas: TCalc.Never"');
  Assert.Contains(R.Out, 'CovSample.pas: Inner.Inner"');
  { A file outside the index: nothing about it is unknown. }
  Assert.AreEqual('matched=0 unmatched=10 unknown=0 routines=0 without=13', Counts(Import('dotted-win64-low.xml')));
end;

procedure TDLV210ImportCoverageTest.NothingRanWarns;
begin
  IndexSource('sample');
  var R: TC4Res:= Import('sample-win64-default.xml');
  var Warning: string:= R.J.GetValue<string>('warning', '');
  Assert.Contains(Warning, LOAD_ADDRESS_SWITCHES);
  Assert.Contains(Warning, '64-bit');
  var T: TC4Res:= FFx.Run(['import-coverage', '--in', TDLPaths.Repo(FIXTURES + 'sample-win64-default.xml'), '--db', FFx.Db]);
  Assert.AreEqual(0, T.Code, T.Out);
  Assert.Contains(T.Out, 'WARNING: ');
  Assert.Contains(T.Out, LOAD_ADDRESS_SWITCHES);
end;

procedure TDLV210ImportCoverageTest.CoveredReportDoesNotWarn;
begin
  IndexSource('sample');
  for var Report: string in ['sample-win32.xml', 'sample-win64-low.xml'] do
  begin
    Assert.AreEqual('', Import(Report).J.GetValue<string>('warning', ''), Report);
    var T: TC4Res:= FFx.Run(['import-coverage', '--in', TDLPaths.Repo(FIXTURES + Report), '--db', FFx.Db]);
    Assert.DoesNotContain(T.Out, 'WARNING');
    Assert.Contains(T.Out, 'did not match: 0');
    Assert.Contains(T.Out, 'unknown: ');
  end;
end;

procedure TDLV210ImportCoverageTest.EmptyReportNamesTheSwitchOrder;
begin
  IndexSource('dotted');
  var R: TC4Res:= FFx.Run(['import-coverage', '--in', TDLPaths.Repo(FIXTURES + 'dotted-no-ife.xml'), '--db', FFx.Db]);
  Assert.AreEqual(EXIT_REFUSED, R.Code, R.Out);
  Assert.Contains(R.Out, '-ife before -u');
  Assert.IsFalse(TFile.Exists(FFx.Db + '.coverage.json'), 'a refused report writes no sidecar');
end;

procedure TDLV210ImportCoverageTest.OnlyTextXmlIsNamed;
begin
  IndexSource('sample');
  var R: TC4Res:= FFx.Run(['import-coverage', '--in', TDLPaths.Repo(FIXTURES + 'sample-win32.es'), '--db', FFx.Db]);
  Assert.AreEqual(EXIT_REFUSED, R.Code, R.Out);
  Assert.Contains(R.Out, 'text XML');
  Assert.DoesNotContain(R.Out, 'EMMA');
  var Help: TC4Res:= FFx.Run(['import-coverage', '--help']);
  Assert.AreEqual(0, Help.Code, Help.Out);
  Assert.Contains(Help.Out, 'text XML');
  Assert.DoesNotContain(Help.Out, 'EMMA');
  Assert.AreNotEqual('emma', Import('sample-win32.xml').J.GetValue<string>('format', ''), 'format name');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210ImportCoverageTest);

end.
