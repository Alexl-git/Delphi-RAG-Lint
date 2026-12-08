unit DLT.T4ds4.ReportEncoding;

/// <summary>Twin of run_report_encoding.ps1: the lint-all REPORT FILE is plain 7-bit ASCII with no BOM: no rules\*.json file carries a non-ASCII character, and a report that fires writeln-in-source has no EF BB BF head and no byte above 127.</summary>
/// <remarks>5 runner checks -> 5 tests, 1:1 (ids = the runner Check names). The runner also copies rules\*.scm / *.json into the engine exe folder; the twin does not write into the lane engine folder (the lane engine already carries its rules). Spawned engine for index and lint-all. Category t4ds4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_report_encoding.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds4')]
  TDLT4ds4ReportEncodingTest = class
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
    procedure T1EncCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4ds4.Common;

const
  IDS: array[0..4] of string = (
    'no rule file carries a non-ASCII character',
    'lint-all wrote the report',
    'the report has no BOM',
    'the report is 7-bit ASCII',
    'the fixture really did fire writeln-in-source');
  SRC_TEXT =
    'unit reportenc;'#10'interface'#10'procedure Noisy;'#10'implementation'#10'procedure Noisy;'#10'begin'#10 +
    '  { fires writeln-in-source, the one rule whose message was not ASCII.'#10 +
    '    Spelled WriteLn exactly: the rule''s #eq? predicate is case-SENSITIVE. }'#10 +
    '  WriteLn(''hello'');'#10'end;'#10'end.'#10;

procedure TDLT4ds4ReportEncodingTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds4reportenc');
  try
    var Bad: string:= '';
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo('rules'), '*.json') do
      if TT4s4.HasNonAscii(TFile.ReadAllText(F, TEncoding.UTF8)) then
        Bad:= Bad + ExtractFileName(F) + ' ';
    FRec.Add(IDS[0], Bad = '', Bad);
    TT4s4.Put(Fx.P('reportenc.pas'), SRC_TEXT);
    var Db: string:= Fx.P('reportenc.sqlite');
    var Report: string:= Fx.P('report.txt');
    TT3.Go(Fx, ['index', Fx.Work, '--db', Db, '--quiet']);
    TT3.Go(Fx, ['lint-all', '--db', Db, '--output', Report]);
    var Wrote: Boolean:= TFile.Exists(Report);
    FRec.Add(IDS[1], Wrote, '');
    var Bytes: TBytes:= (if Wrote then TFile.ReadAllBytes(Report) else nil);
    var Hi: Integer:= TT4s4.HighBytes(Bytes);
    FRec.Add(IDS[2], Wrote and not TT4s4.HasUtf8Bom(Bytes), '');
    FRec.Add(IDS[3], Wrote and (Hi = 0), '(' + IntToStr(Hi) + ' byte(s) >127)');
    FRec.Add(IDS[4], Wrote and TT4s4.Rx(TEncoding.UTF8.GetString(Bytes), 'writeln-in-source'), 'else this asserts nothing about that message');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds4ReportEncodingTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds4ReportEncodingTest.T1EncCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1EncCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds4ReportEncodingTest);

end.
