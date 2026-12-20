unit DLT.V210ruledata.RecordBytes;

/// <summary>Tests of raw-record-write.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v210ruledata')]
  TDLV210RecordBytesTest = class
  public
    /// <summary>A written record with a hole or a pointer is reported; packed, dense, $A1 and library records, and a hole on one
    /// platform only, are silent.</summary>
    [Test] procedure RawWrites;
  end;

implementation

uses
  DLT.V210ruledata.Common;

// positive-control: raw-record-write
procedure TDLV210RecordBytesTest.RawWrites;
begin
  TDataFixture.Check('raw-record-write', [
    'unit uFx;',
    'interface',
    'uses System.Classes, System.SysUtils, System.Types;',
    'type',
    '  THole = record A: Byte; B: Integer; end;',
    '  PHole = ^THole;',
    '  TText = packed record Id: Integer; Name: string; end;',
    '  TDense = record A, B: Integer; end;',
    '  TPacked = packed record A: Byte; B: Integer; end;',
    '  TOneSide = record H: THandle; A: Integer; end;',
    '{$A1}',
    '  TTight = record A: Byte; B: Integer; end;',
    '{$A8}',
    'implementation',
    'procedure P(S: TStream; var F: File; H: THandle; Q: PHole);',
    'var',
    '  R: THole;',
    '  T: TText;',
    '  D: TDense;',
    '  K: TPacked;',
    '  G: TTight;',
    '  O: TOneSide;',
    '  W: TPoint;',
    '  N: Cardinal;',
    'begin',
    '  S.WriteBuffer(R, SizeOf(R));  // HIT',
    '  S.Write(R, SizeOf(THole));  // HIT',
    '  BlockWrite(F, R, SizeOf(R));  // HIT',
    '  FileWrite(H, Q^, SizeOf(Q^));  // HIT',
    '  S.WriteBuffer(T, SizeOf(T));  // HIT',
    '  S.WriteBuffer(D, SizeOf(D));',
    '  S.WriteBuffer(K, SizeOf(K));',
    '  S.WriteBuffer(G, SizeOf(G));',
    '  S.WriteBuffer(O, SizeOf(O));',
    '  S.WriteBuffer(W, SizeOf(W));',
    '  S.WriteBuffer(R.B, SizeOf(R.B));',
    '  S.WriteBuffer(Q^, 3 * SizeOf(THole));  // HIT',
    '  S.WriteBuffer(T, SizeOf(T) - SizeOf(Pointer));',
    '  TransactNamedPipe(H, @D, SizeOf(D), @R, SizeOf(R), N, nil);',
    '  S.ReadBuffer(R, SizeOf(R));',
    '  FillChar(R, SizeOf(R), 0);',
    'end;',
    'end.'], []);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210RecordBytesTest);

end.
