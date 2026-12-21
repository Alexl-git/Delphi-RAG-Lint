unit DLT.V210covgate.Gate;

/// <summary>`coverage`: per-unit lines, coverage of changed lines, the --fail-under gate and its refusals.</summary>
/// <remarks>The reports are written by hand in the shape of DelphiCodeCoverage 1.0.15 with -xml -xmllines (the tool is not installed on
/// the build machine). The changed lines come from a real git repository made in the scratch folder. Category v210covgate.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T4e7.Common;

type
  /// <summary>The `coverage` verb.</summary>
  [TestFixture]
  [Category('v210covgate')]
  TDLV210CovGateTest = class
  strict private
    FFx: TT4e7Fx;
    procedure IndexSource;
    procedure Import(const pLineHits: string; pReportTime: TDateTime);
    procedure CommitBase;
    procedure ChangeLines(pFirst, pLast: Integer);
    function Coverage(const pArgs: array of string): TC4Res;
  public
    /// <summary>Makes the scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Without options: lines that ran per unit and the total; --under lists only the units under the limit.</summary>
    [Test] procedure PlainAnswerPerUnit;
    /// <summary>Gate at the limit passes (3 of 4 lines with --fail-under 75).</summary>
    [Test] procedure GateAtTheLimitPasses;
    /// <summary>Gate just under the limit fails with exit 1 (3 of 4 lines with --fail-under 75.1).</summary>
    [Test] procedure GateJustUnderFails;
    /// <summary>--changed-since counts only the changed lines: 1 of 2, not 2 of 4; the gate follows the changed lines.</summary>
    [Test] procedure ChangedSinceCountsOnlyChangedLines;
    /// <summary>No changed line: "nothing to cover", exit 0, even with a gate of 100.</summary>
    [Test] procedure NoChangedLinesIsNothingToCover;
    /// <summary>Changed lines that the report does not count (a comment): still "nothing to cover".</summary>
    [Test] procedure ChangedLinesThatCannotRunAreNothingToCover;
    /// <summary>No line data (report without -xmllines): exit 2 with the reason, with and without --changed-since.</summary>
    [Test] procedure NoLineDataIsRefused;
    /// <summary>No imported report: exit 2 with the reason.</summary>
    [Test] procedure NoImportedCoverageIsRefused;
    /// <summary>An unknown revision is refused with exit 2.</summary>
    [Test] procedure UnknownRevisionIsRefused;
    /// <summary>A changed file whose coverage is older than its source is refused, never shifted by guess.</summary>
    [Test] procedure StaleChangedFileIsRefused;
    /// <summary>A report written now for a source written an hour earlier is fresh: the sidecar times are local time and read back unshifted, so `coverage --changed-since` does not refuse it.</summary>
    [Test] procedure FreshReportIsNotStaleWestOfUtc;
    /// <summary>A bad percentage and an unknown flag are refused (exit 2, exit 3).</summary>
    [Test] procedure BadArgumentsAreRefused;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.TwinKit;

const
  FIXTURES = 'tests\fixtures\v210importcov\';
  UNIT_FILE = 'DragLint.Plugin.BookmarksCore.pas';
  EXIT_GATE = 1;
  EXIT_REFUSED = 2;
  EXIT_UNKNOWN_FLAG = 3;
  THREE_OF_FOUR = '<file name="' + UNIT_FILE + '">10=1;11=1;12=1;13=0;</file>';
  CHANGED_HALF = '<file name="' + UNIT_FILE + '">10=1;11=0;12=1;13=0;</file>';
  TEXT_REPORT =
    '<?xml version="1.0" encoding="Windows-1252" standalone="no"?>' + #13#10 +
    '<report><data><all name="all classes"><package name="P"><srcfile name="%s">' + #13#10 +
    '<class name="TNobody"><method name="Nothing"><coverage type="line, %%" value="50%%   (1/2)"/></method></class>' + #13#10 +
    '</srcfile></package></all>%s</data></report>' + #13#10;

procedure TDLV210CovGateTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v210covgate');
end;

procedure TDLV210CovGateTest.TearDown;
begin
  FFx.Free;
end;

procedure TDLV210CovGateTest.IndexSource;
begin
  for var Source: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURES + 'dotted')) do
    FFx.Put('src\' + TPath.GetFileName(Source), TFile.ReadAllText(Source));
  Assert.AreEqual(0, FFx.Run(['index', FFx.P('src'), '--db', FFx.Db]).Code, 'index');
end;

{ Imports a hand-made report ('' = a report without linehits) whose file time is pReportTime. }
procedure TDLV210CovGateTest.Import(const pLineHits: string; pReportTime: TDateTime);
begin
  FFx.Put('a.xml', Format(TEXT_REPORT, [UNIT_FILE, if pLineHits = '' then '' else '<linehits>' + pLineHits + '</linehits>']));
  TFile.SetLastWriteTime(FFx.P('a.xml'), pReportTime);
  var R: TC4Res:= FFx.Run(['import-coverage', '--in', FFx.P('a.xml'), '--db', FFx.Db, '--json']);
  Assert.AreEqual(0, R.Code, 'import-coverage: ' + R.Out);
end;

{ A git working copy of the scratch folder with the source committed. }
procedure TDLV210CovGateTest.CommitBase;
begin
  TTwinKit.Tool(FFx.Work, 'git', ['init', '-q']);
  TTwinKit.Tool(FFx.Work, 'git', ['config', 'user.name', 'cg']);
  TTwinKit.Tool(FFx.Work, 'git', ['config', 'user.email', 'cg@example.invalid']);
  TTwinKit.Tool(FFx.Work, 'git', ['config', 'core.autocrlf', 'false']);
  TTwinKit.Tool(FFx.Work, 'git', ['config', 'commit.gpgsign', 'false']);
  TTwinKit.Tool(FFx.Work, 'git', ['add', '--', 'src']);
  TTwinKit.Tool(FFx.Work, 'git', ['commit', '-q', '-m', 'base']);
end;

{ Appends a comment to lines pFirst..pLast of the source: those lines change, the line count does not. }
procedure TDLV210CovGateTest.ChangeLines(pFirst, pLast: Integer);
begin
  var Path: string:= FFx.P('src\' + UNIT_FILE);
  var Text: string:= TFile.ReadAllText(Path);
  var Line:= 1;
  var Out_: string:= '';
  var Start:= 1;
  for var I:= 1 to Length(Text) do
    if Text[I] = #10 then
    begin
      var Piece: string:= Copy(Text, Start, I - Start + 1);
      if (Line >= pFirst) and (Line <= pLast) then
        Piece:= Piece.TrimRight([#13, #10]) + ' // changed' + Copy(Piece, Length(Piece.TrimRight([#13, #10])) + 1, MaxInt);
      Out_:= Out_ + Piece;
      Start:= I + 1;
      Inc(Line);
    end;
  Out_:= Out_ + Copy(Text, Start, MaxInt);
  TFile.WriteAllText(Path, Out_);
end;

function TDLV210CovGateTest.Coverage(const pArgs: array of string): TC4Res;
begin
  var Args: TArray<string>:= ['coverage', '--db', FFx.Db];
  for var A: string in pArgs do
    Args:= Args + [A];
  Result:= FFx.Run(Args);
end;

procedure TDLV210CovGateTest.PlainAnswerPerUnit;
begin
  IndexSource;
  Import(THREE_OF_FOUR, Now + 1);
  var R: TC4Res:= Coverage(['--json']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual(3, R.J.GetValue<Integer>('covered', -1), 'covered');
  Assert.AreEqual(4, R.J.GetValue<Integer>('counted', -1), 'counted');
  Assert.AreEqual(1, R.J.GetValue<TJSONArray>('items').Count, 'one unit');
  Assert.Contains(Coverage([]).Out, 'total: 3 of 4 line(s) ran, 75.0%');
  Assert.AreEqual(0, Coverage(['--under', '70', '--json']).J.GetValue<TJSONArray>('items').Count, 'control: 75% is not under 70');
  Assert.AreEqual(1, Coverage(['--under', '80', '--json']).J.GetValue<TJSONArray>('items').Count, '75% is under 80');
end;

procedure TDLV210CovGateTest.GateAtTheLimitPasses;
begin
  IndexSource;
  Import(THREE_OF_FOUR, Now + 1);
  var R: TC4Res:= Coverage(['--fail-under', '75']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.Contains(R.Out, 'gate passed');
end;

procedure TDLV210CovGateTest.GateJustUnderFails;
begin
  IndexSource;
  Import(THREE_OF_FOUR, Now + 1);
  var R: TC4Res:= Coverage(['--fail-under', '75.1']);
  Assert.AreEqual(EXIT_GATE, R.Code, R.Out);
  Assert.Contains(R.Out, 'gate FAILED');
end;

procedure TDLV210CovGateTest.ChangedSinceCountsOnlyChangedLines;
begin
  IndexSource;
  CommitBase;
  ChangeLines(10, 11);
  Import(CHANGED_HALF, Now + 1);
  var R: TC4Res:= Coverage(['--changed-since', 'HEAD', '--json']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual(2, R.J.GetValue<Integer>('counted', -1), 'only the two changed lines');
  Assert.AreEqual(1, R.J.GetValue<Integer>('covered', -1), 'line 10 ran, line 11 did not');
  Assert.AreEqual(0, Coverage(['--changed-since', 'HEAD', '--fail-under', '50']).Code, 'gate at the limit of the changed lines');
  Assert.AreEqual(EXIT_GATE, Coverage(['--changed-since', 'HEAD', '--fail-under', '51']).Code, 'gate just under');
  Assert.AreEqual(4, Coverage(['--json']).J.GetValue<Integer>('counted', -1), 'control: without --changed-since all four lines count');
end;

procedure TDLV210CovGateTest.NoChangedLinesIsNothingToCover;
begin
  IndexSource;
  CommitBase;
  Import(CHANGED_HALF, Now + 1);
  var R: TC4Res:= Coverage(['--changed-since', 'HEAD', '--fail-under', '100']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.Contains(R.Out, 'nothing to cover');
  Assert.IsTrue(Coverage(['--changed-since', 'HEAD', '--json']).J.GetValue<Boolean>('nothing_to_cover', False), 'JSON flag');
end;

procedure TDLV210CovGateTest.ChangedLinesThatCannotRunAreNothingToCover;
begin
  IndexSource;
  CommitBase;
  ChangeLines(2, 3);
  Import(CHANGED_HALF, Now + 1);
  var R: TC4Res:= Coverage(['--changed-since', 'HEAD', '--fail-under', '100']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.Contains(R.Out, 'nothing to cover');
end;

procedure TDLV210CovGateTest.NoLineDataIsRefused;
begin
  IndexSource;
  CommitBase;
  Import('', Now + 1);
  var R: TC4Res:= Coverage(['--fail-under', '50']);
  Assert.AreEqual(EXIT_REFUSED, R.Code, R.Out);
  Assert.Contains(R.Out, 'no line data');
  Assert.Contains(R.Out, '-xmllines');
  var C: TC4Res:= Coverage(['--changed-since', 'HEAD']);
  Assert.AreEqual(EXIT_REFUSED, C.Code, C.Out);
  Assert.Contains(C.Out, 'no line data');
end;

procedure TDLV210CovGateTest.NoImportedCoverageIsRefused;
begin
  IndexSource;
  var R: TC4Res:= Coverage([]);
  Assert.AreEqual(EXIT_REFUSED, R.Code, R.Out);
  Assert.Contains(R.Out, 'import-coverage');
end;

procedure TDLV210CovGateTest.UnknownRevisionIsRefused;
begin
  IndexSource;
  CommitBase;
  Import(CHANGED_HALF, Now + 1);
  var R: TC4Res:= Coverage(['--changed-since', 'no-such-revision-xyz']);
  Assert.AreEqual(EXIT_REFUSED, R.Code, R.Out);
  Assert.Contains(R.Out, 'ERROR');
end;

procedure TDLV210CovGateTest.StaleChangedFileIsRefused;
begin
  IndexSource;
  CommitBase;
  ChangeLines(10, 11);
  Import(CHANGED_HALF, EncodeDate(2001, 1, 1));
  var R: TC4Res:= Coverage(['--changed-since', 'HEAD', '--fail-under', '10']);
  Assert.AreEqual(EXIT_REFUSED, R.Code, R.Out);
  Assert.Contains(R.Out, 'coverage older than the source');
  Assert.AreEqual(0, Coverage(['--fail-under', '10']).Code, 'control: without --changed-since the old report still answers');
end;

procedure TDLV210CovGateTest.FreshReportIsNotStaleWestOfUtc;
begin
  IndexSource;
  CommitBase;
  ChangeLines(10, 11);
  TFile.SetLastWriteTime(FFx.P('src\' + UNIT_FILE), Now - 1 / 24);
  var Stamp: TDateTime:= Now;
  Import(CHANGED_HALF, Stamp);
  var Sidecar: TJSONObject:= TJSONObject.ParseJSONValue(TFile.ReadAllText(FFx.Db + '.coverage.json')) as TJSONObject;
  try
    Assert.AreEqual(FormatDateTime('yyyy-mm-dd"T"hh:nn:ss', Stamp), Sidecar.GetValue<string>('report_time', ''), 'report_time is written as local time');
  finally
    Sidecar.Free;
  end;
  var R: TC4Res:= Coverage(['--changed-since', 'HEAD', '--json']);
  Assert.AreEqual(0, R.Code, 'a fresh report is not refused as older than its source: ' + R.Out);
  Assert.DoesNotContain(R.Out, 'coverage older than the source');
  Assert.AreEqual(1, R.J.GetValue<Integer>('covered', -1), 'line 10 ran, line 11 did not');
end;

procedure TDLV210CovGateTest.BadArgumentsAreRefused;
begin
  IndexSource;
  Import(THREE_OF_FOUR, Now + 1);
  Assert.AreEqual(EXIT_REFUSED, Coverage(['--fail-under', '150']).Code, 'over 100');
  Assert.AreEqual(EXIT_REFUSED, Coverage(['--fail-under', 'abc']).Code, 'not a number');
  Assert.AreEqual(EXIT_REFUSED, Coverage(['--by', 'file']).Code, 'bad --by');
  Assert.AreEqual(EXIT_UNKNOWN_FLAG, Coverage(['--nope']).Code, 'unknown flag');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210CovGateTest);

end.
