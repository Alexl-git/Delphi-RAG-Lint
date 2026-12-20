unit DLT.V210medbug1.PCharCompare;

/// <summary>Tests of pchar-address-compare.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v210medbug1')]
  TDLV210PCharCompareTest = class
  public
    /// <summary>Two strings cast to PChar are reported; text comparisons and real pointers are silent.</summary>
    [Test] procedure HitsAndNegatives;
  end;

implementation

// positive-control: pchar-address-compare

uses
  DLT.V210medbug1.Common;

// positive-control: pchar-address-compare
procedure TDLV210PCharCompareTest.HitsAndNegatives;
begin
  TShapeFixture.Check('pchar-address-compare', '// HIT', [
    'unit uFx;',
    'interface',
    'implementation',
    'var',
    '  GName: string;',
    'procedure P(const A: string; B: AnsiString; R: Pointer; Q: PChar);',
    'var',
    '  C: string;',
    '  E: PChar;',
    'begin',
    '  if PChar(A) = PChar(C) then Exit;  // HIT',
    '  if (PChar(A)) <> PChar(GName) then Exit;  // HIT',
    '  if PAnsiChar(B) = PAnsiChar(''x'') then Exit;  // HIT',
    '  if PChar(A) = ''abc'' then Exit;',
    '  if PChar(A) = C then Exit;',
    '  if PChar(R) = PChar(A) then Exit;',
    '  if PChar(R) = PChar(Q) then Exit;',
    '  if Q = E then Exit;',
    '  if Q = PChar(A) then Exit;',
    '  if PChar(A) = PChar(Unknown(C)) then Exit;',
    '  if PChar(A) = PChar(A) then Exit;',
    'end;',
    'end.']);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210PCharCompareTest);

end.
