unit DLT.T170p.EncBomInvalidByte;

/// <summary>Twin of run_v1511_ENC_bom_invalid_byte.ps1 (v1511 ENC B07): `lint` of a UTF-8-BOM file that carries an invalid UTF-8 byte must not die FATAL with EEncodingError.</summary>
/// <remarks>Same three checks as the runner: the output has no FATAL / EEncodingError in the fatal shape (the class name at a line start, or the word FATAL; the engine's stderr NOTE legitimately names EEncodingError), the control that the fatal-shape regex detects FATAL and a bare EEncodingError line but not the NOTE shape, and exit code 0 or 1. The file is linted loose, with no --db. Scratch folders come from TC4Fx. Category T170p.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_ENC_bom_invalid_byte.ps1 twin.</summary>
  [TestFixture]
  [Category('T170p')]
  TDLT170pEncBomInvalidByteTest = class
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
    procedure P5EncBomCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Math,
  System.RegularExpressions,
  DLT.Engine,
  DLT.TwinKit;

const
  Utf8Bom: array[0..2] of Byte = ($EF, $BB, $BF);
  BadByte = $E9;
  DetailLen = 120;
  FatalRx = '^\s*(EEncodingError\b|.*\bFATAL\b)';

procedure TDLT170pEncBomInvalidByteTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t170enc');
  try
    var Head: TBytes:= TEncoding.ASCII.GetBytes('unit BomBad;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'// x');
    var Tail: TBytes:= TEncoding.ASCII.GetBytes('y'#13#10#13#10'end.'#13#10);
    TFile.WriteAllBytes(Fx.P('BomBad.pas'), TBytes.Create(Utf8Bom[0], Utf8Bom[1], Utf8Bom[2]) + Head + TBytes.Create(BadByte) + Tail);
    var R: TDLRunResult:= TTwinKit.Eng(Fx, ['lint', Fx.P('BomBad.pas')]);
    var Out: string:= R.StdOut + #10 + R.StdErr;
    FRec.Add('no FATAL / EEncodingError (fatal shape)', not TRegEx.IsMatch(Out, FatalRx, [roIgnoreCase, roMultiLine]), Out.Substring(0, Min(DetailLen, Out.Length)));
    FRec.Add('control: the fatal shape is detected, the NOTE shape is not', TRegEx.IsMatch('FATAL: x', FatalRx, [roIgnoreCase, roMultiLine]) and TRegEx.IsMatch('Unhandled'#10'EEncodingError: bad', FatalRx, [roIgnoreCase, roMultiLine]) and not TRegEx.IsMatch('note: invalid byte (EEncodingError avoided)', FatalRx, [roIgnoreCase, roMultiLine]));
    FRec.Add('exit code 0 or 1', (R.ExitCode = 0) or (R.ExitCode = 1), 'exit=' + R.ExitCode.ToString);
  finally
    Fx.Free;
  end;
end;

procedure TDLT170pEncBomInvalidByteTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170pEncBomInvalidByteTest.P5EncBomCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('P5EncBomCheck', ['no FATAL / EEncodingError (fatal shape)', 'control: the fatal shape is detected, the NOTE shape is not', 'exit code 0 or 1']);
  TDUnitX.RegisterTestFixture(TDLT170pEncBomInvalidByteTest);

end.