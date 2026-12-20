unit DLT.V210rulemod.LoopCounter;

/// <summary>Tests of hand-kept-loop-counter.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v210rulemod')]
  TDLV210LoopCounterTest = class
  public
    /// <summary>A counter set before the loop and raised on every pass is reported; a conditional, reused or later read one is not.</summary>
    [Test] procedure HitsAndNegatives;
  end;

implementation

uses
  DLT.V210rulemod.Common;

// positive-control: hand-kept-loop-counter
procedure TDLV210LoopCounterTest.HitsAndNegatives;
begin
  TModernFixture.Check('hand-kept-loop-counter', [
    'unit uFx;',
    'interface',
    'type',
    '  TKind = (kOne, kTwo);',
    'implementation',
    'procedure Use(var V: Integer);',
    'begin',
    'end;',
    'procedure P(N: Integer; A: TArray<Integer>; B: PByte);',
    'var',
    '  I, K, M: Integer;',
    '  Q: PByte;',
    '  E: TKind;',
    'begin',
    '  K:= 0;',
    '  for E:= Low(TKind) to High(TKind) do',
    '  begin',
    '    A[K]:= 0;',
    '    Inc(K);',
    '  end;',
    '  Q:= B;',
    '  for I:= 0 to N - 1 do',
    '  begin',
    '    Q^:= 0;',
    '    Inc(Q);',
    '  end;',
    '  K:= 0;',
    '  for I:= 0 to N - 1 do',
    '  begin',
    '    A[K]:= I;',
    '    Inc(K);  // HIT',
    '  end;',
    '  K:= 1;',
    '  for I:= 0 to N - 1 do',
    '  begin',
    '    A[I]:= K;',
    '    K:= K + 1;  // HIT',
    '  end;',
    '  K:= 0;',
    '  for I:= 0 to N - 1 do',
    '  begin',
    '    if A[I] > 0 then Continue;',
    '    Inc(K);',
    '  end;',
    '  K:= 0;',
    '  for I:= 0 to N - 1 do',
    '    if A[I] > 0 then Inc(K);',
    '  K:= 0;',
    '  for I:= 0 to N - 1 do',
    '  begin',
    '    Use(K);',
    '    Inc(K);',
    '  end;',
    '  K:= 0;',
    '  for I:= N downto 1 do',
    '  begin',
    '    A[K]:= I;',
    '    Inc(K);',
    '  end;',
    '  K:= 0;',
    '  for I:= 0 to N - 1 do',
    '  begin',
    '    A[K]:= I;',
    '    Inc(K, 2);',
    '  end;',
    '  Use(K);',
    '  for I:= 0 to N - 1 do',
    '  begin',
    '    A[K]:= I;',
    '    Inc(K);',
    '  end;',
    '  M:= 0;',
    '  for I:= 0 to N - 1 do',
    '  begin',
    '    A[M]:= I;',
    '    Inc(M);',
    '  end;',
    '  A[0]:= M;',
    'end;',
    'end.'], False, False);
end;
initialization
  TDUnitX.RegisterTestFixture(TDLV210LoopCounterTest);

end.
