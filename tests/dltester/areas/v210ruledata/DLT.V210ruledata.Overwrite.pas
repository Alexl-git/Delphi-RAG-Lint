unit DLT.V210ruledata.Overwrite;

/// <summary>Tests of overwrite-before-read on Result and on var / out parameters (2.1).</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v210ruledata')]
  TDLV210OverwriteTest = class
  public
    /// <summary>Two plain stores in a row to Result or to a var / out parameter are reported at the first one; a second value
    /// that may raise, reads the variable or follows a nil store is silent.</summary>
    [Test] procedure ResultAndParameters;
  end;

implementation

uses
  DLT.V210ruledata.Common;

// positive-control: overwrite-before-read
procedure TDLV210OverwriteTest.ResultAndParameters;
begin
  TDataFixture.Check('overwrite-before-read', [
    'unit uFx;',
    'interface',
    'implementation',
    'function Compute: Integer;',
    'begin',
    '  Result:= 1;  // HIT',
    '  Result:= 2;',
    'end;',
    'procedure ByVar(var X: Integer; out Y: Integer; N: Integer);',
    'begin',
    '  X:= 1;  // HIT',
    '  X:= N;',
    '  Y:= 0;  // HIT',
    '  Y:= 5;',
    'end;',
    'function Keep(var X: Integer; var I: IInterface; const J: IInterface): Integer;',
    'begin',
    '  Result:= 0;',
    '  Result:= Compute;',
    '  X:= 1;',
    '  X:= X;',
    '  I:= nil;',
    '  I:= J;',
    '  X:= 2;',
    '  Result:= X;',
    '  X:= 3;',
    'end;',
    'end.'], []);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210OverwriteTest);

end.
