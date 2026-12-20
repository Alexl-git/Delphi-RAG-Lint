unit DLT.V210medbug1.CharRange;

/// <summary>Tests of char-range-almost-complete.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v210medbug1')]
  TDLV210CharRangeTest = class
  public
    /// <summary>A range one short of its class is reported; a carry on the last character and other ranges are silent.</summary>
    [Test] procedure HitsAndNegatives;
  end;

implementation

// positive-control: char-range-almost-complete

uses
  DLT.V210medbug1.Common;

// positive-control: char-range-almost-complete
procedure TDLV210CharRangeTest.HitsAndNegatives;
begin
  TShapeFixture.Check('char-range-almost-complete', '// HIT', [
    'unit uFx;',
    'interface',
    'const',
    '  LETTERS = [''a''..''z'', ''A'' .. ''Y''];  // HIT',
    '  DIGITS = [''0''..''9''];',
    'type',
    '  TRow = ''a''..''y'';',
    'implementation',
    'function IsWord(C: Char): Boolean;',
    'begin',
    '  Result:= CharInSet(C, [''a''..''y'']);  // HIT',
    '  case C of',
    '    ''0''..''8'': Result:= True;  // HIT',
    '  end;',
    '  Result:= C in [''a''..''x'', ''1''..''9'', ''a''..''z''];',
    'end;',
    'function Next(C: Char): Char;',
    'begin',
    '  case C of',
    '    ''A''..''Y'': Result:= Succ(C);',
    '    ''Z'': Result:= ''A'';',
    '  end;',
    '  if C in [''0''..''8''] then Result:= Succ(C) else if C = ''9'' then Result:= ''0'';',
    'end;',
    'end.']);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210CharRangeTest);

end.
