unit DLT.V210ruledata.HidesRtl;

/// <summary>Tests of hides-rtl-name.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v210ruledata')]
  TDLV210HidesRtlTest = class
  public
    /// <summary>Variables, parameters, constants, types, enum values and routines with a System name are reported; members,
    /// headings without a body and aliases of the same name are silent.</summary>
    [Test] procedure HitsAndNegatives;
  end;

implementation

uses
  DLT.V210ruledata.Common;

// positive-control: hides-rtl-name
procedure TDLV210HidesRtlTest.HitsAndNegatives;
begin
  TDataFixture.Check('hides-rtl-name', [
    'unit uFx;',
    'interface',
    'type',
    '  Integer = Int64;  // HIT',
    '  Cardinal = System.Cardinal;',
    '  TLevel = (',
    '    Low,  // HIT',
    '    Medium);',
    '  TFoo = class',
    '  public',
    '    Length: Word;',
    '    procedure Delete(Pos: Word);',
    '  end;',
    '  TCallback = procedure(Pos: Word);',
    'const',
    '  MaxInt = 100;  // HIT',
    'procedure Use(Pos: Word);',
    'implementation',
    'procedure TFoo.Delete(Pos: Word);  // HIT',
    'begin',
    'end;',
    'procedure Use(Pos: Word);  // HIT',
    'var',
    '  Copy: Word;  // HIT',
    '  Count: Word;',
    '  procedure Exit;  // HIT',
    '  begin',
    '  end;',
    'begin',
    '  var Str: Word:= 1;  // HIT',
    'end;',
    'end.'], [], False);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210HidesRtlTest);

end.
