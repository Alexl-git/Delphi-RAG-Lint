unit DLT.V210ruledata.ExceptionFlow;

/// <summary>Tests of exception-as-loop-control.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v210ruledata')]
  TDLV210ExceptionFlowTest = class
  public
    /// <summary>A raise caught in the same pass and a conversion replaced by a default are reported; a raise that leaves the
    /// loop, a handler that raises again, and code outside a loop are silent.</summary>
    [Test] procedure HitsAndNegatives;
  end;

implementation

uses
  DLT.V210ruledata.Common;

// positive-control: exception-as-loop-control
procedure TDLV210ExceptionFlowTest.HitsAndNegatives;
begin
  TDataFixture.Check('exception-as-loop-control', [
    'unit uFx;',
    'interface',
    'uses System.Classes, System.SysUtils;',
    'implementation',
    'procedure Use(const S: string); begin end;',
    'procedure Show; begin end;',
    'procedure P(L: TStrings);',
    'var',
    '  I, N: Integer;',
    'begin',
    '  for I:= 0 to L.Count - 1 do',
    '  begin',
    '    try',
    '      if L[I] = '''' then raise EAbort.Create(''skip'');  // HIT',
    '      Use(L[I]);',
    '    except',
    '      on EAbort do Continue;',
    '    end;',
    '    try',
    '      if L[I] = ''x'' then raise EAbort.Create(''shown'');',
    '    except',
    '      on EAbort do Use(''skipped'');',
    '    end;',
    '    try',
    '      N:= StrToInt(L[I]);  // HIT',
    '    except',
    '      N:= 0;',
    '    end;',
    '    try',
    '      N:= StrToInt(L[I]);',
    '    except',
    '      on E: Exception do Use(E.Message);',
    '    end;',
    '    try',
    '      if N = 0 then raise EAbort.Create(''x'');',
    '    except',
    '      on E: Exception do begin Use(E.Message); raise; end;',
    '    end;',
    '    try',
    '      if N = 1 then raise EAbort.Create(''x'');',
    '    except',
    '      on EConvertError do Use('''');',
    '    end;',
    '    try',
    '      if N = 4 then raise Exception.Create(''bad row'');',
    '    except',
    '      Show;',
    '    end;',
    '    try',
    '      if N = 3 then raise Exception.Create(''bad row'');',
    '    except',
    '      on E: Exception do Use(E.Message);',
    '    end;',
    '    if N = 2 then raise EAbort.Create(''stop'');',
    '  end;',
    '  while N > 0 do',
    '  try',
    '    Dec(N);',
    '    if N = 5 then raise Exception.Create(''x'');  // HIT',
    '  except',
    '    N:= 0;',
    '  end;',
    'end;',
    'procedure Once(const S: string);',
    'var',
    '  N, I: Integer;',
    'begin',
    '  try',
    '    N:= StrToInt(S);',
    '  except',
    '    N:= 0;',
    '  end;',
    '  try',
    '    for I:= 0 to N do',
    '      if I = 7 then raise EAbort.Create(''leave both loops'');',
    '  except',
    '    on EAbort do Use('''');',
    '  end;',
    'end;',
    'end.'], []);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210ExceptionFlowTest);

end.
