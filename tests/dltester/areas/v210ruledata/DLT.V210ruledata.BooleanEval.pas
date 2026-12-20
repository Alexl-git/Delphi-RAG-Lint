unit DLT.V210ruledata.BooleanEval;

/// <summary>Tests of full-evaluation-defeats-guard.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v210ruledata')]
  TDLV210BooleanEvalTest = class
  public
    /// <summary>Guards under $B+ are reported; unguarded conditions and code behind $B- are silent.</summary>
    [Test] procedure HitsAndNegatives;
    /// <summary>The same guard is silent by default, inside a conditional directive, and when $B+ is only a comment.</summary>
    [Test] procedure SilentWithoutTheSwitch;
  end;

implementation

uses
  DLT.V210ruledata.Common;

const
  RULE = 'full-evaluation-defeats-guard';

// positive-control: full-evaluation-defeats-guard
procedure TDLV210BooleanEvalTest.HitsAndNegatives;
begin
  TDataFixture.Check(RULE, [
    'unit uFx;',
    'interface',
    'type',
    '  TFoo = class',
    '  public',
    '    Count: Integer;',
    '  end;',
    '  PFoo = ^Integer;',
    'implementation',
    'procedure Before(F: TFoo);',
    'begin',
    '  if (F <> nil) and (F.Count > 0) then Exit;',
    'end;',
    '{$R-,B+}',
    'procedure P(F: TFoo; O: TObject; Q: PFoo; A: array of Integer; I, N: Integer);',
    'begin',
    '  if (F <> nil) and (F.Count > 0) then Exit;  // HIT',
    '  if Assigned(F) and (N > 0) and (F.Count > 0) then Exit;  // HIT',
    '  if (F = nil) or (F.Count = 0) then Exit;  // HIT',
    '  if not Assigned(F) or (F.Count = 0) then Exit;  // HIT',
    '  if (Q <> nil) and (Q^ > 0) then Exit;  // HIT',
    '  if (O is TFoo) and (TFoo(O).Count > 0) then Exit;  // HIT',
    '  if (N <> 0) and (I div N > 2) then Exit;  // HIT',
    '  if (I <= High(A)) and (A[I] > 0) then Exit;  // HIT',
    '  if (F <> nil) and (N > 0) then Exit;',
    '  if (F <> nil) or (N > 0) then Exit;',
    '  if (I > 0) and (N > 0) then Exit;',
    '  if (N <> 0) and (N div I > 2) then Exit;',
    '  if (O <> nil) and (F.Count > 0) then Exit;',
    'end;',
    '{$BOOLEVAL OFF}',
    'procedure Behind(F: TFoo);',
    'begin',
    '  if (F <> nil) and (F.Count > 0) then Exit;',
    'end;',
    'end.'], [], False);
end;

procedure TDLV210BooleanEvalTest.SilentWithoutTheSwitch;
begin
  TDataFixture.Silent(RULE, [
    'unit uFx;',
    '// {$B+}',
    '{$IFDEF LEGACY}{$B+}{$ENDIF}',
    'interface',
    'implementation',
    'const',
    '  TEXT = ''{$B+}'';',
    'procedure P(F: TObject);',
    'begin',
    '  if (F <> nil) and (F.ClassName <> TEXT) then Exit;',
    'end;',
    'end.']);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210BooleanEvalTest);

end.
