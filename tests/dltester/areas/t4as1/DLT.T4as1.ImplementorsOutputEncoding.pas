unit DLT.T4as1.ImplementorsOutputEncoding;

/// <summary>Twin of run_implementors_output_encoding.ps1: `implementors --output` writes 7-bit ASCII without a BOM by default, UTF-8 without a BOM with --output-encoding utf8, and BOM-less UTF-16LE (twice the ASCII length) with --output-encoding utf16, for both --format text and json.</summary>
/// <remarks>Same 11 checks as the runner (V + 5 per format). The engine is SPAWNED with --output; the report files are read back as bytes. Category t4as1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_implementors_output_encoding.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as1')]
  TDLT4as1ImplementorsOutputEncodingTest = class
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
    procedure T1ImplEncodingCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T4as1.Common;

/// <summary>Runs implementors and returns the bytes of the --output file (empty when it was not written).</summary>
function Report(pFx: TC4Fx; const pDb, pName: string; const pExtra: array of string): TBytes;
begin
  var A: TArray<string>:= ['implementors', '--target', 'IWorker', '--db', pDb, '--output', pFx.P(pName)];
  for var S: string in pExtra do
    A:= A + [S];
  TT4.Go(pFx, A);
  Result:= (if TFile.Exists(pFx.P(pName)) then TFile.ReadAllBytes(pFx.P(pName)) else nil);
end;

/// <summary>True when the bytes start with a UTF-8 BOM.</summary>
function HasBom(const pB: TBytes): Boolean;
begin
  Result:= (Length(pB) >= 3) and (pB[0] = $EF) and (pB[1] = $BB) and (pB[2] = $BF);  // dl:ok magic-literal@0b3c -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
end;

/// <summary>True when every byte is below $80.</summary>
function IsAscii(const pB: TBytes): Boolean;
begin
  Result:= True;
  for var X: Byte in pB do
    if X >= $80 then  // dl:ok magic-literal@5d43 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
      Exit(False);
end;

procedure TDLT4as1ImplementorsOutputEncodingTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as1impenc');
  try
    Fx.Put('src\uFixE.pas', TT4.Ln(['unit uFixE;', '', 'interface', '', 'type', '  IWorker = interface', '    [''{11111111-1111-1111-1111-111111111111}'']',
      '    function Work: Integer;', '  end;', '', '  TWorkerAlpha = class(TInterfacedObject, IWorker)', '  public', '    function Work: Integer;', '  end;', '',
      'implementation', '', 'function TWorkerAlpha.Work: Integer;', 'begin', '  Result := 1;', 'end;', '', 'end.']));
    var Db: string:= Fx.P('fx.sqlite');
    TT4.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    FRec.Add('V the fixture index was built', TFile.Exists(Db), Db);
    for var Fmt: string in ['text', 'json'] do
    begin
      var A: TBytes:= Report(Fx, Db, 'a_' + Fmt + '.out', ['--format', Fmt]);
      FRec.Add('V2 POSITIVE CONTROL [' + Fmt + '] default run wrote a report naming TWorkerAlpha',
        (Length(A) > 0) and (TEncoding.ASCII.GetString(A).Contains('TWorkerAlpha')), 'len=' + IntToStr(Length(A)));
      FRec.Add('C16 [' + Fmt + '] default (ascii) output has no UTF-8 BOM', not HasBom(A));
      FRec.Add('C16 [' + Fmt + '] default output is pure 7-bit ASCII', IsAscii(A));
      var U8: TBytes:= Report(Fx, Db, 'u8_' + Fmt + '.out', ['--format', Fmt, '--output-encoding', 'utf8']);
      FRec.Add('C16 [' + Fmt + '] utf8 output has no BOM', (Length(U8) > 0) and not HasBom(U8));
      var U16: TBytes:= Report(Fx, Db, 'u16_' + Fmt + '.out', ['--format', Fmt, '--output-encoding', 'utf16']);
      FRec.Add('C16 [' + Fmt + '] utf16 output is UTF-16LE (option is honoured): twice the ascii length, no BOM',
        (Length(U16) >= 2 * Length(A) - 8) and (Length(U16) > 0) and (U16[1] = 0) and not HasBom(U16) and not ((U16[0] = $FF) and (U16[1] = $FE)),  // dl:ok boolean-expression-complexity@abbf, magic-literal@abbf -- REVIEWED 2026-12-06 DTEST4A: one expectation transcribed from the runner check; splitting it would hide which clause failed; REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
        'len=' + IntToStr(Length(U16)) + ' vs ascii ' + IntToStr(Length(A)));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as1ImplementorsOutputEncodingTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as1ImplementorsOutputEncodingTest.T1ImplEncodingCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function Ids: TArray<string>;
begin
  Result:= ['V the fixture index was built'];
  for var Fmt: string in ['text', 'json'] do
    Result:= Result + ['V2 POSITIVE CONTROL [' + Fmt + '] default run wrote a report naming TWorkerAlpha', 'C16 [' + Fmt + '] default (ascii) output has no UTF-8 BOM',
      'C16 [' + Fmt + '] default output is pure 7-bit ASCII', 'C16 [' + Fmt + '] utf8 output has no BOM',
      'C16 [' + Fmt + '] utf16 output is UTF-16LE (option is honoured): twice the ascii length, no BOM'];
end;

initialization
  TC4Registry.Add('T1ImplEncodingCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4as1ImplementorsOutputEncodingTest);

end.
