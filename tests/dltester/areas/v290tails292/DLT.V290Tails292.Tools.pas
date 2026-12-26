unit DLT.V290Tails292.Tools;

/// <summary>2.9: the field repository tools and the data modules read a list, a seed, a manifest and a connection file that an
/// editor saved as ANSI, and the characters outside ASCII arrive as written.</summary>
/// <remarks>Category v290tails292.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Files with umlauts stored as one byte each.</summary>
  [TestFixture]
  [Category('v290tails292')]
  TDLV290Tails292ToolsTest = class
  private
    FFx: TC4Fx;
    procedure PutAnsi(const pName, pText: string);
  public
    [SetupFixture] procedure SetupFixture;
    [TearDownFixture] procedure TearDownFixture;
    [Test] procedure UiNames_Survive;
    [Test] procedure SeedCsv_Survives;
    [Test] procedure ModuleManifest_Survives;
    [Test] procedure ConnectionFile_Survives;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Variants,
  DRagLint.FieldRepo.EventSide,
  DRagLint.FieldRepo.RegenBuild,
  DRagLint.PipeMod.Registry,
  DRagLint.PipeMod.ModuleMain,
  PipeMod.Excel.Driver,
  PipeMod.ConfFixture.Excel;

const
  CP_ANSI = 1252;
  STREET  = 'Stra' + #$00DF + 'e';
  GREEN   = 'Gr' + #$00FC + 'n';

procedure TDLV290Tails292ToolsTest.PutAnsi(const pName, pText: string);
begin
  var Ansi: TEncoding:= TEncoding.GetEncoding(CP_ANSI);
  try
    ForceDirectories(ExtractFileDir(FFx.P(pName)));
    TFile.WriteAllBytes(FFx.P(pName), Ansi.GetBytes(pText));
  finally
    Ansi.Free;
  end;
end;

procedure TDLV290Tails292ToolsTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v290tools');
  PutAnsi('names.json', '{"routines":["' + STREET + '"],"objects":[],"types":[],"typePrefixes":[],"members":[],"units":[]}');
  PutAnsi('seed.csv', 'NAME'#13#10'"' + GREEN + '"'#13#10);
  PutAnsi('modules.json', '{"data.modules.zz":"C:\\' + GREEN + '\\dl-data-zz.exe"}');
  var Book: TPmConfExcelFixture:= TPmConfExcelFixture.Create(1);
  try
    Book.Prepare(FFx.P(GREEN));
  finally
    Book.Free;
  end;
  var Json: TJSONString:= TJSONString.Create(FFx.P(GREEN + '\conf.xlsx'));
  try
    PutAnsi('conn.json', '{"file":' + Json.Value.Replace('\', '\\').QuotedString('"') + '}');
  finally
    Json.Free;
  end;
end;

procedure TDLV290Tails292ToolsTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

procedure TDLV290Tails292ToolsTest.UiNames_Survive;
begin
  var Names: TFrUiNames:= TFrUiNames.Load(FFx.P('names.json'));
  Assert.AreEqual(STREET, Names.Routines[0]);
end;

procedure TDLV290Tails292ToolsTest.SeedCsv_Survives;
begin
  var Header: TArray<string>;
  var Rows: TArray<TArray<Variant>>:= ReadSeedCsv(FFx.P('seed.csv'), Header);
  Assert.AreEqual(GREEN, VarToStr(Rows[0][0]));
end;

procedure TDLV290Tails292ToolsTest.ModuleManifest_Survives;
begin
  var Found: string:= '';
  for var Info: TPmModuleInfo in PmDiscoverModules(FFx.Work, FFx.P('modules.json')) do
    if Info.Kind = 'zz' then Found:= Info.Path;
  Assert.AreEqual('C:\' + GREEN + '\dl-data-zz.exe', Found);
end;

procedure TDLV290Tails292ToolsTest.ConnectionFile_Survives;
begin
  var Said: string:= '';
  var Code: Integer:= RunCli(ExcelDriverFactory(), ['list', '--conn-file', FFx.P('conn.json')],
    procedure(const pLine: string) begin Said:= Said + pLine + sLineBreak; end,
    procedure(const pLine: string) begin Said:= Said + pLine + sLineBreak; end);
  Assert.AreEqual(0, Code, Said);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290Tails292ToolsTest);

end.
