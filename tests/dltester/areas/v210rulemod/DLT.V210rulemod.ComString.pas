unit DLT.V210rulemod.ComString;

/// <summary>Tests of com-string-ownership.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v210rulemod')]
  TDLV210ComStringTest = class
  public
    /// <summary>Freeing the buffer of a Delphi string and losing a SysAllocString result are reported; raw PWideChar code is not.</summary>
    [Test] procedure HitsAndNegatives;
  end;

implementation

uses
  DLT.V210rulemod.Common;

// positive-control: com-string-ownership
procedure TDLV210ComStringTest.HitsAndNegatives;
begin
  TModernFixture.Check('com-string-ownership', [
    'unit uFx;',
    'interface',
    'implementation',
    'uses Winapi.ActiveX;',
    'procedure P(const S: string; W: WideString; B: PWideChar; U: TUnknownThing);',
    'begin',
    '  SysFreeString(PWideChar(W));  // HIT',
    '  SysFreeString(Pointer(W));  // HIT',
    '  CoTaskMemFree(PWideChar(S));  // HIT',
    '  W:= SysAllocString(PWideChar(S));  // HIT',
    '  W:= SysAllocStringLen(nil, 5);  // HIT',
    '  SysFreeString(B);',
    '  CoTaskMemFree(B);',
    '  B:= SysAllocString(PWideChar(S));',
    '  SysFreeString(U);',
    '  W:= S;',
    'end;',
    'end.'], False, False);
end;
initialization
  TDUnitX.RegisterTestFixture(TDLV210ComStringTest);

end.
