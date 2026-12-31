unit DLT.Hyg.Results;

/// <summary>Pins DLT.Results (PLAN-dltester-temp-hygiene-and-progress section 2): the
/// eight-column line, the one-line 200-character message, failures.log with its 4 KB cap,
/// locked appends from several writers at once, RUN-END counts and rotation keeping 3.</summary>
/// <remarks>Replaces no PowerShell runner (harness self-test, DTEST-HYG 1.66). Category hyg.
/// Every writer here targets a results.tsv in the test's own TDLTemp folder, never the
/// shared file.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>DLT.Results contract tests.</summary>
  [TestFixture]
  [Category('hyg')]
  THygResultsTests = class
  public
    /// <summary>A line has 8 tab-separated columns in plan order.</summary>
    [Test] procedure LineHasEightColumnsInOrder;
    /// <summary>The message column is one line of at most 200 characters.</summary>
    [Test] procedure MessageIsOneLineCappedAt200;
    /// <summary>A message past 200 characters also lands in failures.log, cut at 4 KB.</summary>
    [Test] procedure LongMessageGoesToFailuresLogCapped;
    /// <summary>A short message writes no failures.log.</summary>
    [Test] procedure ShortMessageWritesNoFailuresLog;
    /// <summary>Four writers appending at once lose and tear no line.</summary>
    [Test] procedure ConcurrentWritersKeepEveryLine;
    /// <summary>RUN-START and RUN-END frame the run; RUN-END carries the counts.</summary>
    [Test] procedure RunEndCarriesCounts;
    /// <summary>Past the threshold the file is renamed results-&lt;date&gt;.tsv; only 3 are kept.</summary>
    [Test] procedure RotationKeepsLastThree;
    /// <summary>After the start of a run DLTESTER_RESULTS names another file: a tester that a test starts writes no rows into this run's file.</summary>
    [Test] procedure ResultsPathStaysWithTheRun;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Threading,
  DLT.Temp,
  DLT.Results;  // dl:ok uses-global-census@82b5 -- REVIEWED 2026-12-03 DTEST-HYG: a contract test of DLT.Results reads the two caps it asserts; the other constants are not under test here

const
  COLUMNS = 8;
  COL_RUNID = 1;
  COL_EXE = 2;
  COL_AREA = 3;
  COL_NAME = 4;
  COL_OUTCOME = 5;
  COL_MS = 6;
  COL_MSG = 7;
  SOME_MS = 42;
  LONG_LEN = 9000;
  WRITERS = 4;
  LINES_EACH = 150;
  TINY_ROTATE = 200;
  ROTATIONS = 7;
  KEEP = 3;
  OVER_CAP = 50;
  THREE_TESTS = 3;
  STAMP_GAP_MS = 2;

function NewResults(const pTag: string): string;
begin
  Result:= TPath.Combine(TDLTemp.NewTestDir('HygResults', pTag), 'results.tsv');
end;

function DataLines(const pPath: string): TArray<string>;
begin
  Result:= [];
  for var L: string in TFile.ReadAllLines(pPath) do
    if L <> '' then Result:= Result + [L];
end;

procedure THygResultsTests.ResultsPathStaysWithTheRun;
const
  VAR_NAME = 'DLTESTER_RESULTS';
begin
  var Base: string:= TDLTemp.NewTestDir('HygResults', 'taken');
  var Mine: string:= TDLResultsWriter.DefaultPath(Base);
  var Children: string:= GetEnvironmentVariable(VAR_NAME);
  Assert.AreNotEqual('', Children, 'set by the logger of this run');
  Assert.AreNotEqual(Mine, Children, 'the file of this run');
  var Given: string:= TPath.Combine(Base, 'given.tsv');
  var Others: string:= TPath.Combine(Base, 'others.tsv');
  SetEnvironmentVariable(VAR_NAME, PChar(Given));
  try
    Assert.AreEqual(Given, TDLResultsWriter.TakePath(Base, Others));
    Assert.AreEqual(Others, GetEnvironmentVariable(VAR_NAME), 'what a child inherits');
    Assert.AreEqual(Given, TDLResultsWriter.DefaultPath(Base), 'the run itself still knows its file');
  finally
    SetEnvironmentVariable(VAR_NAME, PChar(Mine));
    TDLResultsWriter.TakePath(Base, Children);
  end;
  Assert.AreEqual(Mine, TDLResultsWriter.DefaultPath(Base));
end;

procedure THygResultsTests.LineHasEightColumnsInOrder;
begin
  var L: string:= TDLResultsWriter.FormatLine(Now, 'run1', 'DLTester1.exe', 'hyg', 'U.TFix.Test', 'PASS', SOME_MS, 'ok');
  var C: TArray<string>:= L.Split([#9]);
  Assert.AreEqual(COLUMNS, Integer(Length(C)), 'columns: ' + L);
  Assert.AreEqual('run1', C[COL_RUNID]);
  Assert.AreEqual('DLTester1.exe', C[COL_EXE]);
  Assert.AreEqual('hyg', C[COL_AREA]);
  Assert.AreEqual('U.TFix.Test', C[COL_NAME]);
  Assert.AreEqual('PASS', C[COL_OUTCOME]);
  Assert.AreEqual(IntToStr(SOME_MS), C[COL_MS]);
  Assert.AreEqual('ok', C[COL_MSG]);
  Assert.IsTrue(C[0].Contains('T'), 'ISO8601 timestamp: ' + C[0]);
end;

procedure THygResultsTests.MessageIsOneLineCappedAt200;
begin
  var M: string:= TDLResultsWriter.OneLine('a'#13#10'b'#9'c' + StringOfChar('x', DLT_RESULT_MSG_MAX));
  Assert.AreEqual(DLT_RESULT_MSG_MAX, Integer(Length(M)), 'capped');
  Assert.IsFalse(M.Contains(#10) or M.Contains(#13) or M.Contains(#9), 'one line, no tab');
  Assert.StartsWith('a b c', M, 'breaks and tabs became spaces');
end;

procedure THygResultsTests.LongMessageGoesToFailuresLogCapped;
begin
  var P: string:= NewResults('long');
  var W: TDLResultsWriter:= TDLResultsWriter.Create(P, 'run1', 'T.exe');
  try
    W.TestLine('hyg', 'U.TFix.Long', doFail, 1, StringOfChar('y', LONG_LEN));
  finally
    W.Free;
  end;
  var Lines: TArray<string>:= DataLines(P);
  Assert.AreEqual(1, Integer(Length(Lines)), 'one results line');
  Assert.AreEqual(DLT_RESULT_MSG_MAX, Integer(Length(Lines[0].Split([#9])[COL_MSG])), 'results message capped');
  var Log: string:= TPath.Combine(ExtractFileDir(P), 'failures.log');
  Assert.IsTrue(TFile.Exists(Log), 'failures.log written');
  var Body: TArray<string>:= DataLines(Log);
  Assert.AreEqual(2, Integer(Length(Body)), 'header + one detail line');
  Assert.Contains(Body[0], 'U.TFix.Long', 'header names the test');
  Assert.AreEqual(DLT_FAILURE_DETAIL_MAX, Integer(Length(Body[1])), 'detail cut at 4 KB');
  Assert.IsTrue(Length(Body[1]) < LONG_LEN - OVER_CAP, 'the cap really cut');
end;

procedure THygResultsTests.ShortMessageWritesNoFailuresLog;
begin
  var P: string:= NewResults('short');
  var W: TDLResultsWriter:= TDLResultsWriter.Create(P, 'run1', 'T.exe');
  try
    W.TestLine('hyg', 'U.TFix.Short', doFail, 1, 'expected 1 got 2');
  finally
    W.Free;
  end;
  Assert.IsFalse(TFile.Exists(TPath.Combine(ExtractFileDir(P), 'failures.log')), 'no failures.log');
  Assert.AreEqual(1, Integer(Length(DataLines(P))), 'positive control: the line itself was written');
end;

procedure THygResultsTests.ConcurrentWritersKeepEveryLine;
begin
  var P: string:= NewResults('concurrent');
  TParallel.For(1, WRITERS,
    procedure(pIdx: Integer)
    begin
      var W: TDLResultsWriter:= TDLResultsWriter.Create(P, 'run' + IntToStr(pIdx), 'T.exe');
      try
        for var I: Integer:= 1 to LINES_EACH do W.TestLine('hyg', Format('U.TFix.T%d_%d', [pIdx, I]), doPass, I, 'm');
      finally
        W.Free;
      end;
    end);
  var Lines: TArray<string>:= DataLines(P);
  Assert.AreEqual(WRITERS * LINES_EACH, Integer(Length(Lines)), 'every line present');
  for var L: string in Lines do
    Assert.AreEqual(COLUMNS, Integer(Length(L.Split([#9]))), 'no torn line: ' + L);
end;

procedure THygResultsTests.RunEndCarriesCounts;
begin
  var P: string:= NewResults('runend');
  var W: TDLResultsWriter:= TDLResultsWriter.Create(P, 'run1', 'T.exe');
  try
    W.RunStart(THREE_TESTS);
    W.TestLine('hyg', 'U.TFix.A', doPass, 1, '');
    W.TestLine('hyg', 'U.TFix.B', doFail, 1, 'boom');
    W.TestLine('hyg', 'U.TFix.C', doSkip, 0, 'ignored');
    W.RunEnd(THREE_TESTS, 1, 1, 1, SOME_MS, 1);
  finally
    W.Free;
  end;
  var Lines: TArray<string>:= DataLines(P);
  Assert.AreEqual(5, Integer(Length(Lines)), 'start + 3 + end');
  Assert.AreEqual('RUN-START', Lines[0].Split([#9])[COL_NAME]);
  var EndCols: TArray<string>:= Lines[4].Split([#9]);
  Assert.AreEqual('RUN-END', EndCols[COL_NAME]);
  Assert.AreEqual('total=3 pass=1 fail=1 skip=1 ms=42 exit=1', EndCols[COL_MSG]);
end;

procedure THygResultsTests.RotationKeepsLastThree;
begin
  var P: string:= NewResults('rotate');
  var W: TDLResultsWriter:= TDLResultsWriter.Create(P, 'run1', 'T.exe');
  try
    W.RotateBytes:= TINY_ROTATE;
    for var I: Integer:= 1 to ROTATIONS do
    begin
      W.RunStart(1);
      W.TestLine('hyg', 'U.TFix.' + StringOfChar('z', TINY_ROTATE), doPass, 1, '');
      Sleep(STAMP_GAP_MS); { distinct millisecond stamps in the rotated names }
    end;
  finally
    W.Free;
  end;
  var Rotated: TArray<string>:= TDirectory.GetFiles(ExtractFileDir(P), 'results-*.tsv');
  Assert.AreEqual(KEEP, Integer(Length(Rotated)), 'kept rotated files');
  Assert.IsTrue(TFile.Exists(P), 'a live results.tsv remains');
end;

initialization
  TDUnitX.RegisterTestFixture(THygResultsTests);

end.
