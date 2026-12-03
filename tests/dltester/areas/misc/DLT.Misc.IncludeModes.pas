unit DLT.Misc.IncludeModes;

/// <summary>Preprocessor include handling: defines-only propagates an include's DEFINE to the parent
/// (also through nested includes), off ignores the include, and the include directive is blanked, never
/// spliced (offset identity).</summary>
/// <remarks>Twin of tests\preprocess\run_include_modes.ps1 (15 checks -> 15 tests, same expectations;
/// the 4 ORACLE-DIFF tests are ignored, as the old runner skips them, when node or the JS oracle is absent).
/// Category misc.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_include_modes.ps1 twin.</summary>
  [TestFixture]
  [Category('misc')]
  TDLMiscIncludeModesTest = class
  strict private
    FWork: string;
    FMain: string;
    FNMain: string;
    FDo: string;
    FOff: string;
    FNDo: string;
    procedure OracleDiff(const pFile: string; const pExtra: array of string; const pOut: string);
  public
    /// <summary>Runs the five preprocess-file calls.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>defines-only: HasX = True line present.</summary>
    [Test] procedure DefinesOnlyTrueLinePresent;
    /// <summary>defines-only: HasX = False line blanked.</summary>
    [Test] procedure DefinesOnlyFalseLineBlanked;
    /// <summary>defines-only: output length equals input length.</summary>
    [Test] procedure DefinesOnlyOffsetIdentity;
    /// <summary>defines-only: Pascal bytes equal the JS oracle bytes.</summary>
    [Test] procedure DefinesOnlyOracle;
    /// <summary>off: HasX = False line present.</summary>
    [Test] procedure OffFalseLinePresent;
    /// <summary>off: HasX = True line blanked.</summary>
    [Test] procedure OffTrueLineBlanked;
    /// <summary>off: output length equals input length.</summary>
    [Test] procedure OffOffsetIdentity;
    /// <summary>off: Pascal bytes equal the JS oracle bytes.</summary>
    [Test] procedure OffOracle;
    /// <summary>off and defines-only outputs differ.</summary>
    [Test] procedure ModesDiffer;
    /// <summary>nested defines-only: Nested = True present (2 levels up).</summary>
    [Test] procedure NestedTruePresent;
    /// <summary>nested defines-only: Nested = False blanked.</summary>
    [Test] procedure NestedFalseBlanked;
    /// <summary>nested defines-only: output length equals input length.</summary>
    [Test] procedure NestedOffsetIdentity;
    /// <summary>nested defines-only: Pascal bytes equal the JS oracle bytes.</summary>
    [Test] procedure NestedOracle;
  end;

implementation

uses
  System.SysUtils,
  DLT.Misc,
  DLT.Paths,
  DLT.WorkDir;

procedure TDLMiscIncludeModesTest.OracleDiff(const pFile: string; const pExtra: array of string; const pOut: string);
begin
  var Why: string;
  if not TMisc.OracleOk(Why) then
    Assert.Pass('SKIP: ' + Why);
  Assert.AreEqual(TMisc.Oracle(pFile, pExtra, FWork), pOut, 'Pascal bytes === JS bytes');
end;

procedure TDLMiscIncludeModesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('incmodes');
  FMain:= TDLPaths.Repo('tests\preprocess\fixtures\uses_inc\main.pas');
  FNMain:= TDLPaths.Repo('tests\preprocess\fixtures\uses_inc_nested\main.pas');
  FDo:= TMisc.Pre(FMain, ['--include-mode', 'defines-only', '--define', 'win64'], FWork);
  FOff:= TMisc.Pre(FMain, ['--include-mode', 'off', '--define', 'win64'], FWork);
  FNDo:= TMisc.Pre(FNMain, ['--include-mode', 'defines-only'], FWork);
end;

procedure TDLMiscIncludeModesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLMiscIncludeModesTest.DefinesOnlyTrueLinePresent;
begin
  Assert.IsTrue(FDo.Contains('const HasX = True;'), 'HasX = True present (FEATURE_X propagated -> THEN branch)');
end;

procedure TDLMiscIncludeModesTest.DefinesOnlyFalseLineBlanked;
begin
  Assert.IsFalse(FDo.Contains('const HasX = False;'), 'HasX = False blanked (ELSE inactive)');
end;

procedure TDLMiscIncludeModesTest.DefinesOnlyOffsetIdentity;  // dl:ok dunitx-test-without-assert@ec43 -- REVIEWED 2026-12-03 DTEST1b: the assertion runs inside the shared helper TMisc.SameLen
begin
  TMisc.SameLen(FMain, FDo, 'Length(output) == Length(input)');
end;

procedure TDLMiscIncludeModesTest.DefinesOnlyOracle;
begin
  OracleDiff(FMain, ['--include-mode', 'defines-only', '--define', 'win64'], FDo);
end;

procedure TDLMiscIncludeModesTest.OffFalseLinePresent;
begin
  Assert.IsTrue(FOff.Contains('const HasX = False;'), 'HasX = False present (config.inc ignored)');
end;

procedure TDLMiscIncludeModesTest.OffTrueLineBlanked;
begin
  Assert.IsFalse(FOff.Contains('const HasX = True;'), 'HasX = True blanked');
end;

procedure TDLMiscIncludeModesTest.OffOffsetIdentity;  // dl:ok dunitx-test-without-assert@fc95 -- REVIEWED 2026-12-03 DTEST1b: the assertion runs inside the shared helper TMisc.SameLen
begin
  TMisc.SameLen(FMain, FOff, 'Length(output) == Length(input)');
end;

procedure TDLMiscIncludeModesTest.OffOracle;
begin
  OracleDiff(FMain, ['--include-mode', 'off', '--define', 'win64'], FOff);
end;

procedure TDLMiscIncludeModesTest.ModesDiffer;
begin
  Assert.AreNotEqual(FDo, FOff, 'off vs defines-only outputs differ (mode selection is real)');
end;

procedure TDLMiscIncludeModesTest.NestedTruePresent;
begin
  Assert.IsTrue(FNDo.Contains('const Nested = True;'), 'Nested = True present (inner.inc NESTED_OK propagated 2 levels up)');
end;

procedure TDLMiscIncludeModesTest.NestedFalseBlanked;
begin
  Assert.IsFalse(FNDo.Contains('const Nested = False;'), 'Nested = False blanked');
end;

procedure TDLMiscIncludeModesTest.NestedOffsetIdentity;  // dl:ok dunitx-test-without-assert@74f5 -- REVIEWED 2026-12-03 DTEST1b: the assertion runs inside the shared helper TMisc.SameLen
begin
  TMisc.SameLen(FNMain, FNDo, 'Length(output) == Length(input)');
end;

procedure TDLMiscIncludeModesTest.NestedOracle;
begin
  OracleDiff(FNMain, ['--include-mode', 'defines-only'], FNDo);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLMiscIncludeModesTest);

end.
