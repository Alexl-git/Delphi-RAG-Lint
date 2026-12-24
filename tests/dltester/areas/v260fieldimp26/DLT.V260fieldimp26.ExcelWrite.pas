unit DLT.V260fieldimp26.ExcelWrite;

/// <summary>The write groups of the PIPEMOD conformance suite (C-WRITE, C-RESUME, C-OWN) against the real Excel driver
/// (2.6 lane FIELDIMP26). Area v220d03 runs the read view of the same driver.</summary>
/// <remarks>A workbook is readable only after `finish`, so the suite finishes before it reads back. Category
/// v260fieldimp26.</remarks>

interface

uses
  System.Classes,
  System.JSON,
  DUnitX.TestFramework,
  PipeMod.ConfFixture.Excel;

type
  /// <summary>An Excel fixture whose read-back takes the first data row for the header (positive control).</summary>
  TBentReadBackFixture = class(TPmConfExcelFixture)
  public
    /// <summary>The read-back conn with header_row 2.</summary>
    /// <param name="pDir">The target folder.</param>
    /// <returns>A new object.</returns>
    function ReadBackConn(const pDir: string): TJSONObject; override;
  end;

  /// <summary>Excel write conformance.</summary>
  [TestFixture]
  [Category('v260fieldimp26')]
  TDLV260ExcelWrite = class
  strict private
    procedure RunGroup(const pGroup: string; pFloor: Integer; pControls: Boolean);
  public
    /// <summary>C-WRITE: acknowledged batches, count, read-back types and values, kill after an ack, checksum
    /// refusals.</summary>
    [Test] procedure WriteGroupPasses;
    /// <summary>C-RESUME: an interrupted job ends with the same rows as an uninterrupted one.</summary>
    [Test] procedure ResumeGroupPasses;
    /// <summary>C-OWN: a foreign folder is refused untouched; with the suite's own control (no stray file).</summary>
    [Test] procedure OwnGroupPasses;
    /// <summary>Positive control: a bent read-back fails C-WRITE and C-RESUME.</summary>
    [Test] procedure BentReadBackFails;
  end;

implementation

uses
  System.SysUtils,
  DRagLint.PipeMod.Driver,
  PipeMod.ConfFixtures,
  PipeMod.Conformance,
  PipeMod.Excel.Driver,
  DLT.Temp;

const
  AREA = 'v260fieldimp26';
  EXCEL_KIND = 'excel';
  BIG_ROWS = 10;
  FLOOR_WRITE = 9;
  FLOOR_RESUME = 7;
  FLOOR_OWN = 10;
  BENT_HEADER_ROW = 2;

function TBentReadBackFixture.ReadBackConn(const pDir: string): TJSONObject;
begin
  Result := inherited ReadBackConn(pDir);
  Result.AddPair('header_row', TJSONNumber.Create(BENT_HEADER_ROW));
end;

{ runs the named groups against the full driver; the counters and every output line come back }
procedure RunSuite(const pFixture: TPmConfFixture; const pGroups: string; pControls: Boolean; const pLines: TStringList;
  out pRan, pFailed: Integer);
var
  VTarget: TPmConfTarget;
  VOptions: TPmConfOptions;
  VSuite: TPmConformance;
  VLines: TStringList;
begin
  VLines := pLines;
  VTarget := Default(TPmConfTarget);
  VTarget.Kind := EXCEL_KIND;
  VTarget.FaultSwitches := pControls;
  VTarget.Factory :=
    function(const pFaults: string): TPipeModDriverFactory
    begin
      Result := ExcelDriverFactory();
    end;
  VOptions := TPmConfOptions.Defaults(TDLTemp.NewTestDir(AREA, 'conf'));
  VOptions.Groups := pGroups;
  VSuite := TPmConformance.Create(VTarget, pFixture, VOptions,
    procedure(const pLine: string)
    begin
      VLines.Add(pLine);
    end);
  try
    VSuite.Run;
    pRan := VSuite.Ran;
    pFailed := VSuite.Failed;
  finally
    VSuite.Free;
  end;
end;

procedure TDLV260ExcelWrite.RunGroup(const pGroup: string; pFloor: Integer; pControls: Boolean);  // dl:ok method-could-be-static@e6fe -- REVIEWED 2026-12-24 SELFLZ26: helper of a DUnitX fixture, kept beside the tests that call it
var
  VFixture: TPmConfFixture;
  VLines: TStringList;
  VRan: Integer;
  VFailed: Integer;
begin
  VLines := TStringList.Create;
  VFixture := TPmConfExcelFixture.Create(BIG_ROWS);
  try
    RunSuite(VFixture, pGroup, pControls, VLines, VRan, VFailed);
    Assert.AreEqual(0, VFailed, VLines.Text);
    Assert.IsTrue(VRan >= pFloor, Format('%d check(s) ran, floor %d: %s', [VRan, pFloor, VLines.Text]));
  finally
    VFixture.Free;
    VLines.Free;
  end;
end;

procedure TDLV260ExcelWrite.WriteGroupPasses;
begin
  RunGroup('C-WRITE', FLOOR_WRITE, False);
end;

procedure TDLV260ExcelWrite.ResumeGroupPasses;
begin
  RunGroup('C-RESUME', FLOOR_RESUME, False);
end;

procedure TDLV260ExcelWrite.OwnGroupPasses;
begin
  RunGroup('C-OWN', FLOOR_OWN, True);
end;

procedure TDLV260ExcelWrite.BentReadBackFails;
var
  VFixture: TPmConfFixture;
  VLines: TStringList;
  VRan: Integer;  // dl:ok local-only-out-arg@ba4f -- REVIEWED 2026-12-24 SELFLZ26: the callee fills it for its other callers; this test asserts on the text or the result
  VFailed: Integer;  // dl:ok local-only-out-arg@a95f -- REVIEWED 2026-12-24 SELFLZ26: the callee fills it for its other callers; this test asserts on the text or the result
begin
  VLines := TStringList.Create;
  VFixture := TBentReadBackFixture.Create(BIG_ROWS);
  try
    RunSuite(VFixture, 'C-WRITE,C-RESUME', False, VLines, VRan, VFailed);
    Assert.IsTrue(VLines.Text.Contains('PASS excel C-WRITE.acks'), 'the write itself works: ' + VLines.Text);
    Assert.IsTrue(VLines.Text.Contains('FAIL excel C-WRITE.read-back-values'), VLines.Text);
    Assert.IsTrue(VLines.Text.Contains('FAIL excel C-RESUME.uninterrupted'), VLines.Text);
  finally
    VFixture.Free;
    VLines.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV260ExcelWrite);

end.
