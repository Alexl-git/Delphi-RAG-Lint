unit DLT.V230overlay23.Overlay;

/// <summary>Tests of variant-record-punning (byte-order overlay) and hides-rtl-name (fields).</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v230overlay23')]
  TDLV230OverlayTest = class
  public
    /// <summary>A byte array overlaid on a scalar of the same size (TWordBytes / TDoubleBytes) is the byte-order idiom and is
    /// silent; two scalars (Integer vs Single) and a byte array over a scalar of another size still fire.</summary>
    [Test] procedure ByteOrderOverlayIsSilent;
    /// <summary>Record and class fields named like a System routine are silent; a local of that name still fires.</summary>
    [Test] procedure FieldsDoNotHideRtlNames;
  end;

implementation

uses
  DLT.V210ruledata.Common;

// positive-control: variant-record-punning
procedure TDLV230OverlayTest.ByteOrderOverlayIsSilent;
begin
  TDataFixture.Check('variant-record-punning', [
    'unit uFx;',
    'interface',
    'implementation',
    'type',
    '  TWordBytes = packed record',
    '    case Integer of',
    '      1: (W: Word);',
    '      2: (B: array[1..2] of Byte);',
    '  end;',
    '  TDoubleBytes = packed record',
    '    case Integer of',
    '      1: (D: Double);',
    '      2: (B: array[1..8] of Byte);',
    '  end;',
    '  TNum = record',
    '    case Integer of',
    '      0: (I: Integer);',
    '      1: (S: Single);',
    '  end;',
    '  TOdd = packed record',
    '    case Integer of',
    '      1: (I: Integer);',
    '      2: (B: array[1..2] of Byte);',
    '  end;',
    'function Swap2(A, B: Byte): Word;',
    'var',
    '  T: TWordBytes;',
    'begin',
    '  T.B[1] := A;',
    '  T.B[2] := B;',
    '  Result := T.W;',
    'end;',
    'function Swap8(A: Byte): Double;',
    'var',
    '  T: TDoubleBytes;',
    'begin',
    '  T.B[1] := A;',
    '  Result := T.D;',
    'end;',
    'function Pun(A: Single): Integer;',
    'var',
    '  N: TNum;',
    'begin',
    '  N.S := A;',
    '  Result := N.I;  // HIT',
    'end;',
    'function OddSize(A: Byte): Integer;',
    'var',
    '  T: TOdd;',
    'begin',
    '  T.B[1] := A;',
    '  Result := T.I;  // HIT',
    'end;',
    'end.'], [], False);
end;

// positive-control: hides-rtl-name
procedure TDLV230OverlayTest.FieldsDoNotHideRtlNames;
begin
  TDataFixture.Check('hides-rtl-name', [
    'unit uFx;',
    'interface',
    'type',
    '  TRec = record',
    '    Length: Word;',
    '    Str: Word;',
    '  end;',
    '  TCls = class',
    '  public',
    '    Copy: Word;',
    '  end;',
    'procedure Use;',
    'implementation',
    'procedure Use;',
    'var',
    '  Length: Integer;  // HIT',
    'begin',
    'end;',
    'end.'], [], False);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230OverlayTest);

end.
