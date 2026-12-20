unit DLT.V210rulemod.ExceptionFormat;

/// <summary>Tests of exception-create-format.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v210rulemod')]
  TDLV210ExceptionFormatTest = class
  public
    /// <summary>A raise of an exception without a Create of its own is reported; one with its own Create or unknown ancestry is not.</summary>
    [Test] procedure HitsAndNegatives;
    /// <summary>Only the hits proven equal are rewritten; the others and every other line stay as they are.</summary>
    [Test] procedure FixRewritesProvenHits;
  end;

implementation

uses
  DLT.V210rulemod.Common;

// positive-control: exception-create-format
procedure TDLV210ExceptionFormatTest.HitsAndNegatives;
begin
  TModernFixture.Check('exception-create-format', [
    'unit uFx;',
    'interface',
    'uses System.SysUtils;',
    'type',
    '  EPlain = class(Exception);',
    '  EDeeper = class(EPlain)',
    '    Code: Integer;',
    '  end;',
    '  EOwn = class(Exception)',
    '    constructor Create(const AText: string);',
    '  end;',
    '  EBelowOwn = class(EOwn);',
    'implementation',
    'constructor EOwn.Create(const AText: string);',
    'begin',
    '  inherited Create(''own '' + AText);',
    'end;',
    'procedure P(N: Integer; const F: TFormatSettings);',
    'begin',
    '  if N = 1 then raise Exception.Create(Format(''a %d'', [N]));  // HIT',
    '  if N = 2 then raise EConvertError.Create(Format(''a %d'', [N]));  // HIT',
    '  if N = 3 then raise EPlain.Create(Format(''a %d'', [N]));  // HIT',
    '  if N = 4 then raise EDeeper.Create(Format(''a %d'', [N]));  // HIT',
    '  if N = 5 then raise EOwn.Create(Format(''a %d'', [N]));',
    '  if N = 6 then raise EBelowOwn.Create(Format(''a %d'', [N]));',
    '  if N = 7 then raise EElsewhere.Create(Format(''a %d'', [N]));',
    '  if N = 8 then raise Exception.Create(Format(''a %f'', [1.5], F));',
    '  if N = 9 then raise Exception.CreateFmt(''a %d'', [N]);',
    '  raise Exception.Create(''a'' + Format(''a %d'', [N]));',
    'end;',
    'end.'], False, False);
end;
procedure TDLV210ExceptionFormatTest.FixRewritesProvenHits;
begin
  TModernFixture.CheckFix('exception-create-format', [
    'unit uFx;',
    'interface',
    'uses System.SysUtils;',
    'implementation',
    'procedure P(N: Integer);',
    'begin',
    '  if N = 1 then raise Exception.Create(Format(''a %d (%s)'', [N, ''x'']));',
    '  raise EConvertError.Create(Format(''a %d'', [N])) at nil;',
    'end;',
    'end.'], [
    'unit uFx;',
    'interface',
    'uses System.SysUtils;',
    'implementation',
    'procedure P(N: Integer);',
    'begin',
    '  if N = 1 then raise Exception.CreateFmt(''a %d (%s)'', [N, ''x'']);',
    '  raise EConvertError.CreateFmt(''a %d'', [N]) at nil;',
    'end;',
    'end.'], False);
end;
initialization
  TDUnitX.RegisterTestFixture(TDLV210ExceptionFormatTest);

end.
