unit DLT.V210n48.Report;

/// <summary>`import-coverage` on the report DelphiCodeCoverage 1.0.15 wrote (-xml -xmllines) for unit DLT.Json of the tester.</summary>
/// <remarks>tests\fixtures\v210n48 holds the report and the unit it measured (a 32-bit console program called
/// the unit's four parsers). Category v210n48.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T4e7.Common;

type
  /// <summary>The wiki example of the `import-coverage` verb.</summary>
  [TestFixture]
  [Category('v210n48')]
  TDLV210N48ReportTest = class
  strict private
    FFx: TT4e7Fx;
  public
    /// <summary>Makes the scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>All 12 routine records match one routine each, and 76 of the 93 counted lines ran.</summary>
    [Test] procedure ReportOfOneUnitMatchesFully;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths;

const
  FIXTURES = 'tests\fixtures\v210n48\';
  RECORDS = 12;
  LINES_COUNTED = 93;
  LINES_COVERED = 76;

procedure TDLV210N48ReportTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v210n48');
end;

procedure TDLV210N48ReportTest.TearDown;
begin
  FFx.Free;
end;

procedure TDLV210N48ReportTest.ReportOfOneUnitMatchesFully;
begin
  FFx.Put('src\DLT.Json.pas', TFile.ReadAllText(TDLPaths.Repo(FIXTURES + 'DLT.Json.pas')));
  Assert.AreEqual(0, FFx.Run(['index', FFx.P('src'), '--db', FFx.Db]).Code, 'index');
  var R: TC4Res:= FFx.Run(['import-coverage', '--in', TDLPaths.Repo(FIXTURES + 'CodeCoverage_Summary.xml'), '--db', FFx.Db, '--json']);
  Assert.AreEqual(0, R.Code, 'import: ' + R.Out);
  Assert.IsNotNull(R.J, 'no JSON: ' + R.Out);
  Assert.AreEqual(RECORDS, R.J.GetValue<Integer>('matched', -1), 'matched: ' + R.Out);
  Assert.AreEqual(0, R.J.GetValue<Integer>('unmatched_records', -1) + R.J.GetValue<Integer>('unknown_records', -1), 'unmatched or unknown: ' + R.Out);
  Assert.AreEqual(LINES_COUNTED, R.J.GetValue<Integer>('lines_counted', -1), 'lines_counted: ' + R.Out);
  Assert.AreEqual(LINES_COVERED, R.J.GetValue<Integer>('lines_covered', -1), 'lines_covered: ' + R.Out);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210N48ReportTest);

end.