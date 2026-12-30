unit DLT.V290lintspeed29b.AnsiSource;

/// <summary>2.9 LINTSPEED29-B: a finding in a source file that is saved as ANSI with umlauts gets a fingerprint like any other. Until
/// 2.8.0 every report with fingerprints (SARIF, --write-baseline, --baseline) ended with EEncodingError on such a file.</summary>
/// <remarks>The unit is stored three times: ANSI, UTF-8 without and with BOM. Category v290lintspeed29b.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>Reports with fingerprints of the same unit in three encodings.</summary>
  [TestFixture]
  [Category('v290lintspeed29b')]
  TDLTV290lintspeed29bAnsiSourceTest = class
  strict private
    FFx: TC4Fx;
    function Lint(const pVerb: TArray<string>; const pKind: string; const pMore: TArray<string>): TDLProcResult;
    procedure SarifHasAFingerprintForEachResult(const pVerb: TArray<string>; const pKind: string);
    procedure BaselineRoundTrip(const pVerb: TArray<string>; const pKind: string);
  public
    /// <summary>Writes the three units and indexes them.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The fingerprint of the line with an umlaut is the one that 2.8.0 wrote for the UTF-8 file, in every encoding.</summary>
    /// <param name="pKind">Folder of the unit.</param>
    [Test]
    [TestCase('ansi', 'ansi')]
    [TestCase('utf8', 'utf8')]
    [TestCase('bom', 'bom')]
    procedure TheFingerprintIsTheOneOf280(const pKind: string);
    /// <summary>lint-all, lint-project and lint of one file write SARIF with a fingerprint for each result.</summary>
    /// <param name="pKind">Folder of the unit.</param>
    [Test]
    [TestCase('ansi', 'ansi')]
    [TestCase('utf8', 'utf8')]
    procedure SarifIsWritten(const pKind: string);
    /// <summary>A baseline is written, and with it nothing is reported; without it the findings are there.</summary>
    /// <param name="pKind">Folder of the unit.</param>
    [Test]
    [TestCase('ansi', 'ansi')]
    [TestCase('utf8', 'utf8')]
    procedure ABaselineIsWrittenAndRead(const pKind: string);
    /// <summary>dump-pp-lex reads the ANSI unit.</summary>
    [Test] procedure DumpPpLexReadsIt;
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  System.SysUtils,
  DLT.T3s1.Common,
  DRagLint.Core.Model,
  DRagLint.Lint.Baseline;

const
  KINDS: array[0..2] of string = ('ansi', 'utf8', 'bom');
  CP_WESTERN = 1252;
  RULE       = 'comparison-same-operands';
  RULE_LINE  = 11;
  { written by the published 2.8.0 for the UTF-8 file, with and without BOM }
  PRINT_280  = '5561cad3fa2946a0178e1da27d5166776f1533bf05577cfba6ac64504b9f90f0';

function UnitText: string;
begin
  Result:= '''
    unit uA;

    interface

    procedure P(AValue: Integer);

    implementation

    procedure P(AValue: Integer);
    begin
      if AValue = AValue then { Gr@n } Exit;
      try
        P(1); // Sch#n
      except
      end;
    end;

    end.

    '''.Replace(#13, '').Replace('@', #$00FC).Replace('#', #$00F6);
end;

function EncodedUnit(const pKind: string): TBytes;
begin
  if pKind = 'ansi' then
  begin
    var Western: TEncoding:= TEncoding.GetEncoding(CP_WESTERN);
    try
      Exit(Western.GetBytes(UnitText));
    finally
      Western.Free;
    end;
  end;
  Result:= TEncoding.UTF8.GetBytes(UnitText);
  if pKind = 'bom' then Result:= TEncoding.UTF8.GetPreamble + Result;
end;

procedure TDLTV290lintspeed29bAnsiSourceTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v290lintspeed29bansi');
  for var Kind: string in KINDS do
  begin
    ForceDirectories(FFx.P(Kind + '\src'));
    TFile.WriteAllBytes(FFx.P(Kind + '\src\uA.pas'), EncodedUnit(Kind));
    var Index: TDLProcResult:= TT3.Go(FFx, ['index', FFx.P(Kind + '\src'), '--db', FFx.P(Kind + '\a.sqlite')], True);
    Assert.AreEqual(0, Index.ExitCode, 'index ' + Index.Both);
  end;
end;

procedure TDLTV290lintspeed29bAnsiSourceTest.TearDownFixture;
begin
  FFx.Free;
end;

function TDLTV290lintspeed29bAnsiSourceTest.Lint(const pVerb: TArray<string>; const pKind: string; const pMore: TArray<string>): TDLProcResult;
begin
  Result:= TT3.Go(FFx, pVerb + ['--db', FFx.P(pKind + '\a.sqlite'), '--library-db', 'none'] + pMore, True);
end;

procedure TDLTV290lintspeed29bAnsiSourceTest.TheFingerprintIsTheOneOf280(const pKind: string);
begin
  var Finding: TLintFinding:= Default(TLintFinding);
  Finding.RuleId   := RULE;
  Finding.FilePath := FFx.P(pKind + '\src\uA.pas');
  Finding.StartLine:= RULE_LINE;
  var Prints: TArray<string>:= TBaseline.PortableFingerprintsOf([Finding], FFx.P(pKind));
  Assert.AreEqual(PRINT_280, Prints[0]);
end;

procedure TDLTV290lintspeed29bAnsiSourceTest.SarifHasAFingerprintForEachResult(const pVerb: TArray<string>; const pKind: string);
begin
  var Run: TDLProcResult:= Lint(pVerb, pKind, ['--format', 'sarif']);
  var Results: Integer:= TRegEx.Matches(Run.StdOut, '"ruleId"').Count;
  Assert.IsTrue(Results > 0, pVerb[0] + ': no result: ' + Run.Both);
  if pVerb[0] <> 'lint-project' then Assert.IsTrue(Run.StdOut.Contains(RULE), pVerb[0] + ': the finding on the line with an umlaut is not there');
  Assert.AreEqual(Results, TRegEx.Matches(Run.StdOut, '"dragLintFinding/v2"').Count, pVerb[0] + ': ' + Run.Both);
end;

procedure TDLTV290lintspeed29bAnsiSourceTest.SarifIsWritten(const pKind: string);
begin
  SarifHasAFingerprintForEachResult(['lint-all', '--no-reindex', '--no-stand-down'], pKind);
  SarifHasAFingerprintForEachResult(['lint', FFx.P(pKind + '\src\uA.pas')], pKind);
  SarifHasAFingerprintForEachResult(['lint-project', '--enable', 'unused-public-symbol'], pKind);
end;

procedure TDLTV290lintspeed29bAnsiSourceTest.BaselineRoundTrip(const pVerb: TArray<string>; const pKind: string);
begin
  var Base: string:= FFx.P(pKind + '\' + pVerb[0] + '.json');
  var Plain: TDLProcResult:= Lint(pVerb, pKind, ['--json']);
  Assert.IsTrue(Plain.StdOut.Contains(RULE), pVerb[0] + ' without baseline: ' + Plain.Both);
  var Written: TDLProcResult:= Lint(pVerb, pKind, ['--write-baseline', Base]);
  Assert.AreEqual(0, Written.ExitCode, pVerb[0] + ' --write-baseline: ' + Written.Both);
  var Read: TDLProcResult:= Lint(pVerb, pKind, ['--json', '--baseline', Base]);
  Assert.AreEqual(0, Read.ExitCode, pVerb[0] + ' --baseline: ' + Read.Both);
  Assert.IsFalse(Read.StdOut.Contains('"rule"'), pVerb[0] + ' --baseline still reports: ' + Read.StdOut);
end;

procedure TDLTV290lintspeed29bAnsiSourceTest.ABaselineIsWrittenAndRead(const pKind: string);
begin
  BaselineRoundTrip(['lint-all', '--no-reindex', '--no-stand-down'], pKind);
  BaselineRoundTrip(['lint', FFx.P(pKind + '\src\uA.pas')], pKind);
end;

procedure TDLTV290lintspeed29bAnsiSourceTest.DumpPpLexReadsIt;
begin
  var Run: TDLProcResult:= TT3.Go(FFx, ['dump-pp-lex', '--file', FFx.P('ansi\src\uA.pas')], True);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV290lintspeed29bAnsiSourceTest);

end.
