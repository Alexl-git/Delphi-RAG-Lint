unit DLT.V240fieldimptail24.Tails;

/// <summary>2.4 row FIELDIMPTAIL24: tails of FIELDIMP24 / XLSXW24 -- (1) the standalone `import --new` of a write
/// module finishes its target, (4) `data modules` carries the protocol rev of a module, (5) Firebird INT128 NUMERIC /
/// DECIMAL map to the BCD accessor.</summary>
/// <remarks>Category v240fieldimptail24. Every workbook is written under a DLTester temp folder.</remarks>

interface

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  DUnitX.TestFramework;

type
  /// <summary>The tails.</summary>
  [TestFixture]
  [Category('v240fieldimptail24')]
  TDLV240fieldimptail24Tails = class
  private
    class function RunCliText(const pArgs: TArray<string>; out pOut, pErr: string): Integer; static;
  public
    /// <summary>Tail 1: `dl-data-excel import --new` of an export folder leaves a workbook that lists the imported
    /// table; control: the source workbook lists the same table.</summary>
    [Test] procedure StandaloneImportFinishesWorkbook;
    /// <summary>Tail 4: the module info JSON of a probed module carries "rev" = the protocol rev its hello stated;
    /// control: an unprobed record has no rev (and no version).</summary>
    [Test] procedure ModuleInfoCarriesProtocolRev;
    /// <summary>Tail 5: Firebird type 26 (INT128) with sub_type 1 (NUMERIC) or 2 (DECIMAL) maps to AsBCD / TBCD;
    /// control: sub_type 3 stays unmapped, and the plain INT128 (sub_type 0) is unchanged.</summary>
    [Test] procedure Int128NumericMapsToBcd;
  end;

implementation

uses
  System.IOUtils,
  DRagLint.PipeMod.Registry,
  DRagLint.PipeMod.ModuleMain,
  DRagLint.FieldRepo.FbTypes,
  PipeMod.ConfFixtures,
  PipeMod.ConfFixture.Excel,
  PipeMod.Excel.Driver,
  DLT.Temp;

const
  AREA = 'v240fieldimptail24';
  TABLE_NAME = 'ALLTYPES';
  FIXTURE_ROWS = 10;
  REV_EXPECTED = 2;
  EXIT_WARNINGS = 1;
  FB_INT128 = 26;
  FB_SUB_NUMERIC = 1;
  FB_SUB_DECIMAL = 2;
  FB_SUB_BAD = 3;
  FB_LEN_NONE = 0;

class function TDLV240fieldimptail24Tails.RunCliText(const pArgs: TArray<string>; out pOut, pErr: string): Integer;
var
  VOut: string;
  VErr: string;
begin
  VOut := '';
  VErr := '';
  Result := RunCli(ExcelDriverFactory(), pArgs,  // dl:ok empty-argument-list@261b -- REVIEWED 2026-12-22 v240 FIELDIMPTAIL24: ExcelDriverFactory returns the factory reference; without () Delphi would pass the function itself (E2010)
    procedure(const pLine: string)
    begin
      VOut := VOut + pLine + sLineBreak;
    end,
    procedure(const pLine: string)
    begin
      VErr := VErr + pLine + sLineBreak;
    end);
  pOut := VOut;
  pErr := VErr;
end;

procedure TDLV240fieldimptail24Tails.StandaloneImportFinishesWorkbook;
var
  VFixture: TPmConfFixture;
  VWork: string;
  VConnIn: string;
  VConnOut: string;
  VExport: string;
  VTarget: string;
  VOut: string;
  VErr: string;
begin
  VFixture := TPmConfExcelFixture.Create(FIXTURE_ROWS);
  try
    VWork := TDLTemp.NewTestDir(AREA, 'import');
    VFixture.Prepare(TPath.Combine(VWork, 'book'));
    VConnIn := TPath.Combine(VWork, 'in.json');
    TFile.WriteAllText(VConnIn, '{"file":' + TJSONString.Create(TPath.Combine(VWork, 'book\conf.xlsx')).ToJSON + '}',
      TEncoding.ASCII);
    VExport := TPath.Combine(VWork, 'export');
    Assert.AreEqual(0, RunCliText(['export', '--conn-file', VConnIn, '--out', VExport, '--table', TABLE_NAME], VOut, VErr),
      'export: ' + VOut + VErr);
    Assert.AreEqual(0, RunCliText(['list', '--conn-file', VConnIn], VOut, VErr), VErr);
    Assert.IsTrue(VOut.Contains(TABLE_NAME), 'control: the source workbook lists the table: ' + VOut);
    VTarget := TPath.Combine(VWork, 'new\out.xlsx');
    TDirectory.CreateDirectory(TPath.GetDirectoryName(VTarget));
    VConnOut := TPath.Combine(VWork, 'out.json');
    TFile.WriteAllText(VConnOut, '{"file":' + TJSONString.Create(VTarget).ToJSON + '}', TEncoding.ASCII);
    { exit 1 = done with warnings: the fixture has an i64 beyond 2^53, written as text (W_PRECISION_TEXT) }
    Assert.IsTrue(RunCliText(['import', '--conn-file', VConnOut, '--from', VExport, '--new'], VOut, VErr) in [0, EXIT_WARNINGS],
      'import: ' + VOut + VErr);
    Assert.IsTrue((VOut + VErr).Contains('finished '), 'the import reports the finished workbook: ' + VOut + VErr);
    Assert.IsTrue(TFile.Exists(VTarget), 'the standalone import must leave the workbook ' + VTarget + ': ' + VOut + VErr);
    Assert.AreEqual(0, RunCliText(['list', '--conn-file', VConnOut], VOut, VErr), 'list of the new workbook: ' + VErr);
    Assert.IsTrue(VOut.Contains(TABLE_NAME), 'the new workbook lists the imported table: ' + VOut);
  finally
    VFixture.Free;
  end;
end;

procedure TDLV240fieldimptail24Tails.ModuleInfoCarriesProtocolRev;
var
  VInfo: TPmModuleInfo;
  VUnprobed: TPmModuleInfo;
  VJson: TJSONObject;
  VBare: TJSONObject;
begin
  VInfo := Default(TPmModuleInfo);
  VInfo.Kind := 'fake';
  VInfo.Version := '2.4.0';
  VInfo.ProtocolRev := REV_EXPECTED;
  VJson := PmModuleInfoToJson(VInfo);
  try
    Assert.AreEqual(REV_EXPECTED, VJson.GetValue<Integer>('rev', -1), 'rev of a probed module: ' + VJson.ToJSON);
  finally
    VJson.Free;
  end;
  VUnprobed := Default(TPmModuleInfo);
  VUnprobed.Kind := 'fake';
  VBare := PmModuleInfoToJson(VUnprobed);
  try
    Assert.IsNull(VBare.GetValue('rev'), 'control: an unprobed module states no rev: ' + VBare.ToJSON);
  finally
    VBare.Free;
  end;
end;

procedure TDLV240fieldimptail24Tails.Int128NumericMapsToBcd;
var
  VAccessor: string;
  VVar: string;
begin
  Assert.IsTrue(TryFbFieldAccessor(FB_INT128, FB_SUB_NUMERIC, VAccessor), 'INT128 NUMERIC has an entry');
  Assert.AreEqual('AsBCD', VAccessor);
  Assert.IsTrue(TryFbFieldVarType(FB_INT128, FB_SUB_DECIMAL, FB_LEN_NONE, VVar), 'INT128 DECIMAL has an entry');
  Assert.AreEqual('TBCD', VVar);
  Assert.IsTrue(TryFbFieldAccessor(FB_INT128, 0, VAccessor), 'control: plain INT128 unchanged');
  Assert.AreEqual('AsBCD', VAccessor);
  Assert.IsFalse(TryFbFieldAccessor(FB_INT128, FB_SUB_BAD, VAccessor), 'control: sub_type 3 stays unmapped');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240fieldimptail24Tails);

end.
