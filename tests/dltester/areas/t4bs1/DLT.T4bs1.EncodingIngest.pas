unit DLT.T4bs1.EncodingIngest;

/// <summary>Twin of run_encoding_ingest.ps1: a Latin-1 unit (bytes 0xAE / 0xA9 in a string literal) and a UTF-16LE unit with a BOM are NOT skipped by `index`, produce symbols, and the transcoded literal is found by `query --text`.</summary>
/// <remarks>Same 12 checks as the runner (one test per Check line). Both fixture files are written as bytes in the scratch folder (the sources of this area stay 7-bit ASCII: the high bytes are built from char codes). The engine is SPAWNED (DLT.T3s1.Common). Category t4bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_encoding_ingest.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs1')]
  TDLT4bs1EncodingIngestTest = class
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
    procedure T1EncodingIngestCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4bs1.Common;

const
  CRLF = #13#10;
  /// <summary>Latin-1 code points of the registered-sign and copyright-sign characters.</summary>
  RegSign = #$AE;
  CopySign = #$A9;

/// <summary>Whether a byte occurs in an array.</summary>
function HasByte(const pBytes: TBytes; pByte: Byte): Boolean;
begin
  Result:= False;
  for var B: Byte in pBytes do
    if B = pByte then
      Exit(True);
end;

/// <summary>Symbol count of the `Name -> N symbols` line of an index run, -1 when the line is absent.</summary>
function SymbolsOf(const pText, pFile: string; out pFound: Boolean): Integer;
begin
  var M: TMatch:= TRegEx.Match(pText, pFile + '\s*->\s*(\d+)\s+symbols', [roIgnoreCase]);
  pFound:= M.Success;
  Result:= (if M.Success then StrToInt(M.Groups[1].Value) else -1);
end;

procedure TDLT4bs1EncodingIngestTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs1encoding');
  try
    var HbText: string:= 'unit HighByte;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'resourcestring' + CRLF +
      '  C = ''Micronite ' + RegSign + ' Copyright' + CopySign + ''';' + CRLF + CRLF + 'implementation' + CRLF + CRLF + 'end.' + CRLF;
    var HbPath: string:= Fx.P('HighByte.pas');
    var Latin1: TEncoding:= TEncoding.GetEncoding(28591);  // dl:ok large-magic-number@378d, magic-literal@378d -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    try
      TFile.WriteAllBytes(HbPath, Latin1.GetBytes(HbText));
    finally
      Latin1.Free;
    end;
    var HbBytes: TBytes:= TFile.ReadAllBytes(HbPath);
    FRec.Add('HighByte.pas has 0xAE byte', HasByte(HbBytes, $AE));  // dl:ok magic-literal@2ee6 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    FRec.Add('HighByte.pas has 0xA9 byte', HasByte(HbBytes, $A9));  // dl:ok magic-literal@5747 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check

    var U16Text: string:= 'unit Utf16;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'resourcestring' + CRLF + '  D = ''WideUnit token'';' + CRLF + CRLF +
      'implementation' + CRLF + CRLF + 'end.' + CRLF;
    var U16Path: string:= Fx.P('Utf16.pas');
    var Utf16: TEncoding:= TUnicodeEncoding.Create;
    try
      TFile.WriteAllBytes(U16Path, Utf16.GetPreamble + Utf16.GetBytes(U16Text));
    finally
      Utf16.Free;
    end;
    var U16Bytes: TBytes:= TFile.ReadAllBytes(U16Path);
    FRec.Add('Utf16.pas starts FF FE (UTF-16LE BOM)', (Length(U16Bytes) > 1) and (U16Bytes[0] = $FF) and (U16Bytes[1] = $FE));  // dl:ok magic-literal@e82f -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check

    var Ran: TDLProcResult:= TT3.Go(Fx, ['index', Fx.Work, '--db', Fx.Db]);
    var R: string:= Ran.Both;
    FRec.Add('index exits 0', Ran.ExitCode = 0, R);
    var Found: Boolean;
    var HbSyms: Integer:= SymbolsOf(R, 'HighByte\.pas', Found);
    var HbSkipped: Boolean:= TT4.Rx(R, 'SKIP\s+\S*HighByte\.pas');
    FRec.Add('HighByte.pas indexed (-> line present)', Found);
    FRec.Add('HighByte.pas NOT skipped', not HbSkipped);
    FRec.Add('HighByte.pas produced symbols (> 0)', HbSyms > 0, 'got ' + IntToStr(HbSyms));
    var U16Syms: Integer:= SymbolsOf(R, 'Utf16\.pas', Found);
    var U16Skipped: Boolean:= TT4.Rx(R, 'SKIP\s+\S*Utf16\.pas');
    FRec.Add('Utf16.pas indexed (-> line present)', Found);
    FRec.Add('Utf16.pas NOT skipped', not U16Skipped);
    FRec.Add('Utf16.pas produced symbols (> 0)', U16Syms > 0, 'got ' + IntToStr(U16Syms));
    var Q: TDLProcResult:= TT3.Go(Fx, ['query', '--text', 'Micronite', '--substring', '--db', Fx.Db]);
    FRec.Add('query --text Micronite exits 0', Q.ExitCode = 0);
    FRec.Add('query --text finds the transcoded literal', TT4.Rx(Q.Both, 'Micronite'), Q.Both);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs1EncodingIngestTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs1EncodingIngestTest.T1EncodingIngestCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1EncodingIngestCheck', ['HighByte.pas has 0xAE byte', 'HighByte.pas has 0xA9 byte', 'Utf16.pas starts FF FE (UTF-16LE BOM)', 'index exits 0',
    'HighByte.pas indexed (-> line present)', 'HighByte.pas NOT skipped', 'HighByte.pas produced symbols (> 0)', 'Utf16.pas indexed (-> line present)',
    'Utf16.pas NOT skipped', 'Utf16.pas produced symbols (> 0)', 'query --text Micronite exits 0', 'query --text finds the transcoded literal']);
  TDUnitX.RegisterTestFixture(TDLT4bs1EncodingIngestTest);

end.
