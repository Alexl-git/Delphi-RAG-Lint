unit DLT.V210rulemod.UnusedTypeParam;

/// <summary>Tests of unused-type-parameter.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v210rulemod')]
  TDLV210UnusedTypeParamTest = class
  public
    /// <summary>A type parameter named nowhere else is reported; one used by a field, a body, a constraint or an override is not.</summary>
    [Test] procedure HitsAndNegatives;
  end;

implementation

uses
  DLT.V210rulemod.Common;

// positive-control: unused-type-parameter
procedure TDLV210UnusedTypeParamTest.HitsAndNegatives;
begin
  TModernFixture.Check('unused-type-parameter', [
    'unit uFx;',
    'interface',
    'type',
    '  TEmpty<T> = class  // HIT',
    '    X: Integer;',
    '  end;',
    '  TPair<K; V: class> = record  // HIT',
    '    Key: K;',
    '  end;',
    '  TCall<T> = reference to function: Integer;  // HIT',
    '  ITag<T> = interface',
    '  end;',
    '  TFwd<T> = class;',
    '  TFwd<T> = class',
    '    Next: TFwd<T>;',
    '  end;',
    '  TField<T> = class',
    '    F: T;',
    '  end;',
    '  TBodyOnly<T> = class',
    '    function Name: string;',
    '  end;',
    '  TBound<T; L: TList<T>> = class',
    '    F: L;',
    '  end;',
    '  TTool = class',
    '    procedure Idle<T>(X: Integer);  // HIT',
    '    procedure Works<T>(X: Integer);',
    '    procedure Virt<T>(X: Integer); virtual;',
    '  end;',
    'implementation',
    'function TBodyOnly<T>.Name: string;',
    'begin',
    '  Result:= GetTypeName(TypeInfo(T));',
    'end;',
    'procedure TTool.Idle<T>(X: Integer);',
    'begin',
    'end;',
    'procedure TTool.Works<T>(X: Integer);',
    'begin',
    '  X:= SizeOf(T);',
    'end;',
    'procedure TTool.Virt<T>(X: Integer);',
    'begin',
    'end;',
    'end.'], False, True);
end;
initialization
  TDUnitX.RegisterTestFixture(TDLV210UnusedTypeParamTest);

end.
