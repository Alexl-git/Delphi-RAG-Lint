unit DLT.L4ps.CsvEncoding;

/// <summary>L4-PRODSMALL-167 OD-3: GenMemTableFromCsvFile reads a user CSV with the BOM winning, else UTF-8, else the
/// ANSI code page when the bytes are not valid UTF-8.</summary>
/// <remarks>New test (no runner twin). Each case writes the file as raw bytes into a scratch folder and checks the
/// generated Delphi text for the umlaut field name. Category lint.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Encoding detection of the user-CSV reader.</summary>
  [TestFixture]
  [Category('lint')]
  TDLCsvEncodingTest = class
  strict private
    FWork: string;
  public
    /// <summary>A fresh scratch folder per test.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>UTF-8 without a BOM reads as UTF-8.</summary>
    [Test] procedure Utf8WithoutBomIsRead;
    /// <summary>UTF-8 with a BOM reads as UTF-8 and the BOM is not part of the first field name.</summary>
    [Test] procedure Utf8WithBomIsRead;
    /// <summary>Bytes that are not valid UTF-8 read as the ANSI code page.</summary>
    [Test] procedure LegacyAnsiIsRead;
    /// <summary>A UTF-16 LE BOM wins over the UTF-8 guess.</summary>
    [Test] procedure Utf16BomWins;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.FieldRepo.CsvMemTable,
  DLT.WorkDir;

const
  HEADER = 'FieldName,FieldType,Size,Kind'#13#10;
  ROW    = 'Gr'#$F6#$DF'e,String,20,Data'#13#10;
  WANT   = 'lDef.Name := ''Gr'#$F6#$DF'e'';';

/// <summary>Writes ABody encoded with AEnc (preamble AWithBom) into AWork and returns the generated text.</summary>
function Generate(const AWork: string; AEnc: TEncoding; AWithBom: Boolean): string;  // dl:ok boolean-flag-parameter@b20e -- REVIEWED 2026-12-07 INT-MERGE-167: test helper; the flag IS the case under test (file with / without preamble), two routines would duplicate the body
var
  Path: string;
  Bytes: TBytes;
begin
  Path:= TPath.Combine(AWork, 'user.csv');
  Bytes:= AEnc.GetBytes(HEADER + ROW);
  if AWithBom then Bytes:= AEnc.GetPreamble + Bytes;
  TFile.WriteAllBytes(Path, Bytes);
  Result:= GenMemTableFromCsvFile(Path, 'T');
end;

procedure TDLCsvEncodingTest.Setup;
begin
  FWork:= TDLWorkDir.New('l4ps-csvenc');
end;

procedure TDLCsvEncodingTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCsvEncodingTest.Utf8WithoutBomIsRead;
begin
  Assert.Contains(Generate(FWork, TEncoding.UTF8, False), WANT);
end;

procedure TDLCsvEncodingTest.Utf8WithBomIsRead;
begin
  Assert.Contains(Generate(FWork, TEncoding.UTF8, True), WANT);
end;

procedure TDLCsvEncodingTest.LegacyAnsiIsRead;
begin
  Assert.Contains(Generate(FWork, TEncoding.ANSI, False), WANT);
end;

procedure TDLCsvEncodingTest.Utf16BomWins;
begin
  Assert.Contains(Generate(FWork, TEncoding.Unicode, True), WANT);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCsvEncodingTest);

end.