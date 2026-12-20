unit DLT.V210rulemod.RtlLoop;

/// <summary>Tests of hand-written-rtl-loop.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v210rulemod')]
  TDLV210RtlLoopTest = class
  public
    /// <summary>Repeat, clear, copy and search loops are reported; managed elements, unknown lists and loops that do more are not.</summary>
    [Test] procedure HitsAndNegatives;
    /// <summary>Only the hits proven equal are rewritten; the others and every other line stay as they are.</summary>
    [Test] procedure FixRewritesProvenHits;
  end;

implementation

uses
  DLT.V210rulemod.Common;

// positive-control: hand-written-rtl-loop
procedure TDLV210RtlLoopTest.HitsAndNegatives;
begin
  TModernFixture.Check('hand-written-rtl-loop', [
    'unit uFx;',
    'interface',
    'uses System.Generics.Collections;',
    'type',
    '  TRows = array of string;',
    'implementation',
    'const',
    '  PAD = '' '';',
    'function F(N: Integer; const A, B: TArray<Byte>; R: TRows; L: TList<Integer>; Q: TObject; X: Integer): Integer;',
    'var',
    '  I: Integer;',
    '  S: string;',
    '  C: array[0..9] of Integer;',
    '  D: array of Integer;',
    '  W: array of string;',
    'begin',
    '  for I:= 1 to N do S:= S + '' '';  // HIT',
    '  for I:= 1 to N do S:= PAD + S;  // HIT',
    '  for I:= 0 to 9 do C[I]:= 0;  // HIT',
    '  for I:= 0 to N do B[I]:= A[I];  // HIT',
    '  for I:= 0 to L.Count - 1 do if L[I] = X then Exit(I);  // HIT',
    '  for I:= 0 to High(D) do  // HIT',
    '    if X = D[I] then',
    '    begin',
    '      Result:= I;',
    '      Break;',
    '    end;',
    '  for I:= 0 to N - 1 do if D[I] = X then Exit(I);',
    '  for I:= 1 to N do S:= S + ''  '';',
    '  for I:= 1 to N do S:= S + S[I];',
    '  for I:= 0 to High(W) do W[I]:= '''';',
    '  for I:= 0 to 9 do C[I]:= I;',
    '  for I:= 0 to 9 do C[I]:= A[I];',
    '  for I:= 1 to 9 do C[I]:= C[I];',
    '  for I:= 1 to 9 do C[I]:= C[I - 1];',
    '  for I:= 0 to Q.Count - 1 do if Q[I] = X then Exit(I);',
    '  for I:= 0 to L.Count - 1 do if L[I] = I then Exit(I);',
    '  for I:= 0 to L.Count - 1 do if L[I] = X then Inc(Result);',
    '  for I:= 1 to N do begin S:= S + '' ''; Inc(Result); end;',
    'end;',
    'end.'], False, False);
end;
procedure TDLV210RtlLoopTest.FixRewritesProvenHits;
begin
  TModernFixture.CheckFix('hand-written-rtl-loop', [
    'unit uFx;',
    'interface',
    'implementation',
    'procedure P(N: Integer; W: Int64; var G: string);',
    'var',
    '  I: Integer;',
    '  S: string;',
    '  A: AnsiString;',
    'begin',
    '  for I:= 1 to N do S:= S + '' '';',
    '  for I:= 0 to N - 1 do',
    '    S:= ''-'' + S;',
    '  for I:= 1 to 8 do begin S:= S + ''0''; end;',
    '  for I:= 2 to N do S:= S + '' '';',
    '  for I:= 1 to W do S:= S + '' '';',
    '  for I:= 1 to N do A:= A + '' '';',
    'end;',
    'end.'], [
    'unit uFx;',
    'interface',
    'implementation',
    'procedure P(N: Integer; W: Int64; var G: string);',
    'var',
    '  I: Integer;',
    '  S: string;',
    '  A: AnsiString;',
    'begin',
    '  S:= S + StringOfChar('' '', N);',
    '  S:= StringOfChar(''-'', N) + S;',
    '  S:= S + StringOfChar(''0'', 8);',
    '  for I:= 2 to N do S:= S + '' '';',
    '  for I:= 1 to W do S:= S + '' '';',
    '  for I:= 1 to N do A:= A + '' '';',
    'end;',
    'end.'], False);
end;
initialization
  TDUnitX.RegisterTestFixture(TDLV210RtlLoopTest);

end.
