unit DLT.V210rulemod.DefaultArgument;

/// <summary>Tests of argument-equals-default.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v210rulemod')]
  TDLV210DefaultArgumentTest = class
  public
    /// <summary>Trailing arguments that repeat the defaults are reported; overloads, other values and arguments before a needed one are not.</summary>
    [Test] procedure HitsAndNegatives;
    /// <summary>Only the hits proven equal are rewritten; the others and every other line stay as they are.</summary>
    [Test] procedure FixRewritesProvenHits;
  end;

implementation

uses
  DLT.V210rulemod.Common;

// positive-control: argument-equals-default
procedure TDLV210DefaultArgumentTest.HitsAndNegatives;
begin
  TModernFixture.Check('argument-equals-default', [
    'unit uFx;',
    'interface',
    'const',
    '  LIMIT = 7;',
    'type',
    '  TThing = class',
    '    procedure Run(X: Integer; const S: string = ''a;b''; B: Boolean = False);',
    '    procedure Two(X: Integer; Y: Integer = 0); overload;',
    '    procedure Two(X: string); overload;',
    '  end;',
    'procedure Glob(A, B: Integer; C: Pointer = nil);',
    'procedure Lim(A: Integer = LIMIT);',
    'implementation',
    'procedure TThing.Run(X: Integer; const S: string; B: Boolean);',
    'begin',
    'end;',
    'procedure TThing.Two(X, Y: Integer);',
    'begin',
    'end;',
    'procedure TThing.Two(X: string);',
    'begin',
    'end;',
    'procedure Glob(A, B: Integer; C: Pointer);',
    'begin',
    'end;',
    'procedure Lim(A: Integer);',
    'begin',
    'end;',
    'procedure P(T: TThing);',
    'begin',
    '  T.Run(1, ''a;b'', False);  // HIT',
    '  T.Run(1, ''x'', False);  // HIT',
    '  Glob(1, 2, nil);  // HIT',
    '  Lim(LIMIT);  // HIT',
    '  T.Run(1, ''a;b'', True);',
    '  T.Run(1, ''A;B'');',
    '  T.Run(0);',
    '  T.Two(1, 0);',
    '  Glob(0, 0);',
    '  Lim(7);',
    'end;',
    'end.'], True, False);
end;
procedure TDLV210DefaultArgumentTest.FixRewritesProvenHits;
begin
  TModernFixture.CheckFix('argument-equals-default', [
    'unit uFx;',
    'interface',
    'const',
    '  LIMIT = 7;',
    'procedure Run(X: Integer; const S: string = ''a;b''; B: Boolean = False);',
    'procedure Lim(A: Integer = LIMIT);',
    'procedure Num(A: Integer = 3);',
    'implementation',
    'procedure Run(X: Integer; const S: string; B: Boolean);',
    'begin',
    'end;',
    'procedure Lim(A: Integer);',
    'begin',
    'end;',
    'procedure Num(A: Integer);',
    'begin',
    'end;',
    'procedure P;',
    'begin',
    '  Run(1, ''a;b'', False);',
    '  Run(1, ''x'', False);',
    '  Num(3);',
    '  Lim(LIMIT);',
    '  Run(1, ''x'' { why }, False);',
    'end;',
    'end.'], [
    'unit uFx;',
    'interface',
    'const',
    '  LIMIT = 7;',
    'procedure Run(X: Integer; const S: string = ''a;b''; B: Boolean = False);',
    'procedure Lim(A: Integer = LIMIT);',
    'procedure Num(A: Integer = 3);',
    'implementation',
    'procedure Run(X: Integer; const S: string; B: Boolean);',
    'begin',
    'end;',
    'procedure Lim(A: Integer);',
    'begin',
    'end;',
    'procedure Num(A: Integer);',
    'begin',
    'end;',
    'procedure P;',
    'begin',
    '  Run(1);',
    '  Run(1, ''x'');',
    '  Num();',
    '  Lim(LIMIT);',
    '  Run(1, ''x'' { why }, False);',
    'end;',
    'end.'], True);
end;
initialization
  TDUnitX.RegisterTestFixture(TDLV210DefaultArgumentTest);

end.
