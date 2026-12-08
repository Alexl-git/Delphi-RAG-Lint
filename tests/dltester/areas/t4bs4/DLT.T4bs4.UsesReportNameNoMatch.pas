unit DLT.T4bs4.UsesReportNameNoMatch;

/// <summary>Twin of run_uses_report_name_no_match.ps1: uses-report --name that matches ZERO source units refuses (exit 2, ERROR on stderr, no output file, a pre-existing output file untouched) instead of answering "0 source units" with exit 0; a matching --name and a run without --name are unchanged.</summary>
/// <remarks>Same 12 checks as the runner (one test per Check line). Two units urA (uses urB) and urB are written under the scratch folder and indexed there; the csv files are scratch files. The engine is SPAWNED (DLT.T3s1.Common). Category t4bs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_uses_report_name_no_match.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs4')]
  TDLT4bs4UsesReportNameNoMatchTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1UsesReportNameNoMatchCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;


procedure TDLT4bs4UsesReportNameNoMatchTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs4urn');
  try
    Fx.Put('src\urA.pas', 'unit urA;'#10#10'interface'#10#10'uses urB;'#10#10'type'#10'  TAlpha = class'#10'    FB: TBeta;'#10'  end;'#10#10'implementation'#10#10'end.'#10);
    Fx.Put('src\urB.pas', 'unit urB;'#10#10'interface'#10#10'type'#10'  TBeta = class'#10'    FCount: Integer;'#10'  end;'#10#10'implementation'#10#10'end.'#10);
    var Db: string:= Fx.P('ur.sqlite');
    FRec.Add('index exits 0', TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db, '--quiet']).ExitCode = 0);
    // 1: positive control, a matching --name still works
    var Csv1: string:= Fx.P('match.csv');
    var R1: TDLProcResult:= TT3.Go(Fx, ['uses-report', '--output', Csv1, '--name', 'urA', '--db', Db]);
    var Rows1: Integer:= 0;
    if TFile.Exists(Csv1) then
      for var L: string in TFile.ReadAllLines(Csv1) do
        Inc(Rows1, Ord(L <> ''));
    Dec(Rows1);
    FRec.Add('1a --name urA exits 0', R1.ExitCode = 0, 'exit=' + IntToStr(R1.ExitCode) + ' err=' + R1.StdErr);
    FRec.Add('1b --name urA writes >= 1 data row (urA -> urB)', Rows1 >= 1, 'rows=' + IntToStr(Rows1));
    FRec.Add('1c summary line is "uses-report: 1 source units, N rows written to <csv>"', TT4s.Rx(R1.StdOut, '(?m)^uses-report: 1 source units, \d+ rows written to ' + TRegEx.Escape(Csv1) + '\s*$'), 'out=' + R1.StdOut);
    // 2: the gap, a --name that matches nothing must refuse
    var Csv2: string:= Fx.P('nomatch.csv');
    var R2: TDLProcResult:= TT3.Go(Fx, ['uses-report', '--output', Csv2, '--name', 'NoSuchUnit', '--db', Db]);
    FRec.Add('2a --name NoSuchUnit exits 2', R2.ExitCode = 2, 'exit=' + IntToStr(R2.ExitCode));
    FRec.Add('2b stderr carries "ERROR: uses-report: no index passed contains a source unit named NoSuchUnit"', TT4s.Rx(R2.StdErr, '(?m)^ERROR: uses-report: no index passed contains a source unit named NoSuchUnit\b'), 'err=' + R2.StdErr);
    FRec.Add('2c no output file is written', not TFile.Exists(Csv2));
    FRec.Add('2d stdout does NOT carry the "0 source units" summary', not TT4s.Rx(R2.StdOut, '0 source units'), 'out=' + R2.StdOut);
    var Csv3: string:= Fx.P('preexisting.csv');
    Fx.Put('preexisting.csv', 'sentinel,do,not,touch'#10);
    var Sent: string:= TFile.ReadAllText(Csv3);
    var R3: TDLProcResult:= TT3.Go(Fx, ['uses-report', '--output', Csv3, '--name', 'NoSuchUnit', '--db', Db]);
    FRec.Add('2e pre-existing output file is untouched on refusal', (R3.ExitCode = 2) and (TFile.ReadAllText(Csv3) = Sent), 'exit=' + IntToStr(R3.ExitCode));
    // 3: no --name, unchanged
    var Csv4: string:= Fx.P('all.csv');
    var R4: TDLProcResult:= TT3.Go(Fx, ['uses-report', '--output', Csv4, '--db', Db]);
    FRec.Add('3a no --name exits 0', R4.ExitCode = 0, 'exit=' + IntToStr(R4.ExitCode) + ' err=' + R4.StdErr);
    FRec.Add('3b no --name reports 2 source units with the normal summary', TT4s.Rx(R4.StdOut, '(?m)^uses-report: 2 source units, \d+ rows written to '), 'out=' + R4.StdOut);
    FRec.Add('3c no --name writes the output file', TFile.Exists(Csv4));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs4UsesReportNameNoMatchTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs4UsesReportNameNoMatchTest.T1UsesReportNameNoMatchCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UsesReportNameNoMatchCheck', ['index exits 0',
    '1a --name urA exits 0',
    '1b --name urA writes >= 1 data row (urA -> urB)',
    '1c summary line is "uses-report: 1 source units, N rows written to <csv>"',
    '2a --name NoSuchUnit exits 2',
    '2b stderr carries "ERROR: uses-report: no index passed contains a source unit named NoSuchUnit"',
    '2c no output file is written',
    '2d stdout does NOT carry the "0 source units" summary',
    '2e pre-existing output file is untouched on refusal',
    '3a no --name exits 0',
    '3b no --name reports 2 source units with the normal summary',
    '3c no --name writes the output file']);
  TDUnitX.RegisterTestFixture(TDLT4bs4UsesReportNameNoMatchTest);

end.