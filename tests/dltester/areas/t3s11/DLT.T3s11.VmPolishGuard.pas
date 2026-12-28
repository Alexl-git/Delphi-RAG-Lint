unit DLT.T3s11.VmPolishGuard;

/// <summary>Twin of run_vm_polish_guard.ps1 (bug-fix wave 1.31.5 lane 1, found on a clean Delphi-5 VM). V-A: a binary .dfm (FF 0A 00 'THTTPSERVER' 00 ... 'TPF0') and a bare TPF0 stream must be reported with TDFMParser's own diagnostic ("binary DFM (TPF0) -- save as Text DFM ...") and NOT as "parse error (1,1)". V-B: `index` must not write "FTS5 probe: AVAILABLE" to stderr. Controls: P1 a TEXT dfm in the same folder is indexed with no diagnostic, P2 the binary dfm is still not indexed as a form (no rows). lint / lint-all must not crash on the binary dfm; since 2.11 lint-all names the damaged form file and ends with exit code 2.</summary>
/// <remarks>11 runner checks -> 11 tests, 1:1 (ids = the runner's Check names). The three form files and their units are built in the scratch folder byte for byte as the runner does; every engine call is a SPAWNED engine (stdout and stderr kept apart for the V-B check, merged where the runner merges with 2&gt;&amp;1). The runner's lint-all writes its report to a file under TEMP; the twin writes it into the scratch folder. Category t3s11.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_vm_polish_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s11')]
  TDLT3s11VmPolishGuardTest = class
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
    procedure T1VmPolishCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T3s1.Common;

const
  ID_VA = 'V-A binary-DFM diagnostic appears';
  ID_VA_NOPARSE = 'V-A no "parse error" for the binary dfm';
  ID_VA2 = 'V-A2 bare TPF0 dfm: binary diagnostic names uTpfForm.dfm';
  ID_VA2_NOPARSE = 'V-A2 bare TPF0 dfm: no parse error';
  ID_P2 = 'P2 binary dfm yields no object rows';
  ID_P1 = 'P1 text dfm indexed';
  ID_P1B = 'P1b diagnostic names only the binary file';
  ID_LINT = 'lint <binary.dfm> does not raise';
  ID_LINTALL = 'lint-all over the fixture DB does not raise';
  ID_LINTALL_CTL = 'lint-all control: still reports/finishes on the text dfm + pas (non-empty output)';
  ID_VB = 'V-B stderr has no "FTS5 probe: AVAILABLE"';

function Ascii(const pText: string): TBytes;
begin
  Result:= TEncoding.ASCII.GetBytes(pText);
end;

function Raw(const pBytes: array of Byte): TBytes;
begin
  SetLength(Result, Length(pBytes));
  for var I: Integer:= 0 to High(pBytes) do
    Result[I]:= pBytes[I];
end;

function Cat(const pParts: array of TBytes): TBytes;
begin
  Result:= nil;
  for var P: TBytes in pParts do
    Result:= Result + P;
end;

function UnitText(const pName, pType: string): string;
begin
  Result:= 'unit ' + pName + ';'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  ' + pType + ' = class'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
end;

procedure TDLT3s11VmPolishGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s11vm');
  try
    var Src: string:= Fx.P('src');
    TDirectory.CreateDirectory(Src);
    // Binary DFM: resource header FF 0A 00 'THTTPSERVER' 00 then a TPF0 stream.
    TFile.WriteAllBytes(TPath.Combine(Src, 'uBinForm.dfm'), Cat([Raw([$FF, $0A, $00]), Ascii('THTTPSERVER'), Raw([$00, $30, $10, $00, $00]), Ascii('TPF0'),  // dl:ok magic-literal@9a88 -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
      Raw([$0B]), Ascii('THTTPSERVER'), Raw([$0B]), Ascii('HTTPServer1'), Raw([$00, $00])]));  // dl:ok magic-literal@27d7 -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
    TFile.WriteAllBytes(TPath.Combine(Src, 'uBinForm.pas'), Ascii(UnitText('uBinForm', 'TBinForm')));
    // Bare TPF0 stream (no FF 0A 00 resource header): EnsureUtf8Bytes must not transcode it.
    TFile.WriteAllBytes(TPath.Combine(Src, 'uTpfForm.dfm'), Cat([Ascii('TPF0'), Raw([$0B]), Ascii('TTpfForm'), Raw([$05]), Ascii('TpfF1'), Raw([$E9, $FF, $80, $00, $00])]));  // dl:ok magic-literal@6ff5 -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
    TFile.WriteAllBytes(TPath.Combine(Src, 'uTpfForm.pas'), Ascii(UnitText('uTpfForm', 'TTpfForm')));
    TFile.WriteAllBytes(TPath.Combine(Src, 'uTxtForm.dfm'), Ascii('object TxtForm: TTxtForm'#13#10'  Left = 0'#13#10'  Caption = ''text form'''#13#10'end'#13#10));

    var Db: string:= Fx.P('t.sqlite');
    var Idx: TDLProcResult:= TT3.Go(Fx, ['index', Src, '--db', Db]);
    var So: string:= Idx.StdOut;
    var Se: string:= Idx.StdErr;
    var All: string:= So + #10 + Se;

    FRec.Add(ID_VA, C4Rx(All, 'binary DFM \(TPF0\) -- save as Text DFM'), All);
    FRec.Add(ID_VA_NOPARSE, not C4Rx(All, 'parse error'), All);
    FRec.Add(ID_VA2, C4Rx(All, 'uTpfForm\.dfm: binary DFM \(TPF0\) -- save as Text DFM'), All);
    FRec.Add(ID_VA2_NOPARSE, not C4Rx(All, 'uTpfForm\.dfm[^\r\n]*parse error'), All);
    FRec.Add(ID_P2, not C4Rx(TT3.Go(Fx, ['query', '--text', 'HTTPServer1', '--db', Db, '--source', 'dfm']).Both, 'uBinForm\.dfm'), '');

    FRec.Add(ID_P1, C4Rx(TT3.Go(Fx, ['query', '--text', 'text form', '--db', Db, '--source', 'dfm']).Both, 'uTxtForm\.dfm'), All);
    FRec.Add(ID_P1B, not C4Rx(All, 'uTxtForm\.dfm[^\r\n]*(binary|parse error)'), All);

    var Lo: TDLProcResult:= TT3.Go(Fx, ['lint', TPath.Combine(Src, 'uBinForm.dfm'), '--db', Db]);
    FRec.Add(ID_LINT, (Lo.ExitCode < 2) and not C4Rx(Lo.Both, 'EEncodingError|Exception'), Lo.Both);
    var La: TDLProcResult:= TT3.Go(Fx, ['lint-all', '--output', Fx.P('lintall.txt'), '--db', Db]);
    { since 2.11 a damaged form file is named and the run does not count as a complete one }
    FRec.Add(ID_LINTALL, (La.ExitCode = 2) and C4Rx(La.Both, 'file\(s\) not read') and C4Rx(La.Both, 'uTpfForm\.dfm') and not C4Rx(La.Both, 'EEncodingError|Exception'), La.Both);
    FRec.Add(ID_LINTALL_CTL, La.Both.Trim.Length > 0, La.Both);
    FRec.Add(ID_VB, not C4Rx(Se, 'FTS5 probe: AVAILABLE'), Se);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s11VmPolishGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s11VmPolishGuardTest.T1VmPolishCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1VmPolishCheck', [ID_VA, ID_VA_NOPARSE, ID_VA2, ID_VA2_NOPARSE, ID_P2, ID_P1, ID_P1B, ID_LINT, ID_LINTALL, ID_LINTALL_CTL, ID_VB]);
  TDUnitX.RegisterTestFixture(TDLT3s11VmPolishGuardTest);

end.
