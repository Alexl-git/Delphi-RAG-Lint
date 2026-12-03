unit DLT.Misc.AsmQuotes;

/// <summary>Preprocessor lexer quote handling: a MASM "..." asm string and an unpaired quote never
/// swallow directives on later lines; a directive inside '...' stays inert.</summary>
/// <remarks>Twin of tests\preprocess\run_asm_quotes.ps1 (10 checks -> 10 tests, same expectations;
/// the 3 ORACLE-DIFF tests are ignored, as the old runner skips them, when node or the JS oracle is absent).
/// Category misc.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_asm_quotes.ps1 twin.</summary>
  [TestFixture]
  [Category('misc')]
  TDLMiscAsmQuotesTest = class
  strict private
    FWork: string;
    FF1: string;
    FF2: string;
    FF3: string;
    FOut1: string;
    FOut2: string;
    FOut3: string;
    procedure OracleDiff(const pFile, pOut: string);
  public
    /// <summary>Runs preprocess-file on the three fixtures.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>asm_quotes: output length equals input length.</summary>
    [Test] procedure AsmQuotesLength;
    /// <summary>asm_quotes: Pascal bytes equal the JS oracle bytes.</summary>
    [Test] procedure AsmQuotesOracle;
    /// <summary>asm_quotes: the dquoted apostrophe does not swallow the ENDIF (var ok1 survives).</summary>
    [Test] procedure AsmQuotesEndifSurvives;
    /// <summary>stray_quote: output length equals input length.</summary>
    [Test] procedure StrayQuoteLength;
    /// <summary>stray_quote: Pascal bytes equal the JS oracle bytes.</summary>
    [Test] procedure StrayQuoteOracle;
    /// <summary>stray_quote: the stray quote is line-bounded (var ok3 survives).</summary>
    [Test] procedure StrayQuoteLineBounded;
    /// <summary>dir_in_string: output length equals input length.</summary>
    [Test] procedure DirInStringLength;
    /// <summary>dir_in_string: Pascal bytes equal the JS oracle bytes.</summary>
    [Test] procedure DirInStringOracle;
    /// <summary>dir_in_string: a directive inside a string is ignored (var bad absent).</summary>
    [Test] procedure DirInStringBadAbsent;
    /// <summary>dir_in_string: post-string code is active (var ok2 present).</summary>
    [Test] procedure DirInStringOkPresent;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Misc,
  DLT.Paths,
  DLT.WorkDir;

procedure TDLMiscAsmQuotesTest.OracleDiff(const pFile, pOut: string);
begin
  var Why: string;
  if not TMisc.OracleOk(Why) then
    Assert.Pass('SKIP: ' + Why);
  Assert.AreEqual(TMisc.Oracle(pFile, [], FWork), pOut, 'Pascal bytes === JS bytes');
end;

procedure TDLMiscAsmQuotesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('asmquotes');
  FF1:= TDLPaths.Repo('tests\preprocess\fixtures\asm_quotes.pas');
  FF2:= TDLPaths.Repo('tests\preprocess\fixtures\stray_quote.pas');
  FF3:= TDLPaths.Repo('tests\preprocess\fixtures\dir_in_string.pas');
  FOut1:= TMisc.Pre(FF1, [], FWork);
  FOut2:= TMisc.Pre(FF2, [], FWork);
  FOut3:= TMisc.Pre(FF3, [], FWork);
end;

procedure TDLMiscAsmQuotesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLMiscAsmQuotesTest.AsmQuotesLength;  // dl:ok dunitx-test-without-assert@32a9 -- REVIEWED 2026-12-03 DTEST1b: the assertion runs inside the shared helper TMisc.SameLen
begin
  TMisc.SameLen(FF1, FOut1, 'Length(output) == Length(input)');
end;

procedure TDLMiscAsmQuotesTest.AsmQuotesOracle;
begin
  OracleDiff(FF1, FOut1);
end;

procedure TDLMiscAsmQuotesTest.AsmQuotesEndifSurvives;
begin
  Assert.IsTrue(FOut1.Contains('var ok1'), 'var ok1 survives');
end;

procedure TDLMiscAsmQuotesTest.StrayQuoteLength;  // dl:ok dunitx-test-without-assert@5036 -- REVIEWED 2026-12-03 DTEST1b: the assertion runs inside the shared helper TMisc.SameLen
begin
  TMisc.SameLen(FF2, FOut2, 'Length(output) == Length(input)');
end;

procedure TDLMiscAsmQuotesTest.StrayQuoteOracle;
begin
  OracleDiff(FF2, FOut2);
end;

procedure TDLMiscAsmQuotesTest.StrayQuoteLineBounded;
begin
  Assert.IsTrue(FOut2.Contains('var ok3'), 'var ok3 survives');
end;

procedure TDLMiscAsmQuotesTest.DirInStringLength;  // dl:ok dunitx-test-without-assert@8cb4 -- REVIEWED 2026-12-03 DTEST1b: the assertion runs inside the shared helper TMisc.SameLen
begin
  TMisc.SameLen(FF3, FOut3, 'Length(output) == Length(input)');
end;

procedure TDLMiscAsmQuotesTest.DirInStringOracle;
begin
  OracleDiff(FF3, FOut3);
end;

procedure TDLMiscAsmQuotesTest.DirInStringBadAbsent;
begin
  Assert.IsFalse(FOut3.Contains('var bad'), 'directive inside string still ignored (bad absent)');
end;

procedure TDLMiscAsmQuotesTest.DirInStringOkPresent;
begin
  Assert.IsTrue(FOut3.Contains('var ok2'), 'post-string code active (ok2 present)');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLMiscAsmQuotesTest);

end.
