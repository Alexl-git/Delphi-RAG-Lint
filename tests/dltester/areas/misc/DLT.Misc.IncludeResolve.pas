unit DLT.Misc.IncludeResolve;

/// <summary>Nearest-first {$I} resolution beyond the current directory: a parent's subdirectory, two
/// levels up, nearest copy wins, unresolvable stays blanked 1:1, and --no-near-search restores
/// strict same-directory resolution.</summary>
/// <remarks>Twin of tests\preprocess\run_include_resolve.ps1 (15 checks -> 15 tests, same expectations;
/// the 4 ORACLE-DIFF tests are ignored, as the old runner skips them, when node or the JS oracle is absent).
/// Category misc.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_include_resolve.ps1 twin.</summary>
  [TestFixture]
  [Category('misc')]
  TDLMiscIncludeResolveTest = class
  strict private
    FWork: string;
    FEl: string;
    FDefs: string;
    FShadow: string;
    FMissing: string;
    FOutEl: string;
    FOutDefs: string;
    FOutShadow: string;
    FOutMissing: string;
    FOutStrict: string;
    procedure OracleDiff(const pFile, pOut: string);
  public
    /// <summary>Runs the five preprocess-file calls (defines-only mode).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Parent subdir Common/ found (var ok survives).</summary>
    [Test] procedure ParentSubdirFound;
    /// <summary>uses_eldefs: length invariant.</summary>
    [Test] procedure EldefsLength;
    /// <summary>uses_eldefs: oracle diff.</summary>
    [Test] procedure EldefsOracle;
    /// <summary>Two levels up found (var ok2 survives).</summary>
    [Test] procedure TwoLevelsUpFound;
    /// <summary>uses_defs: length invariant.</summary>
    [Test] procedure DefsLength;
    /// <summary>uses_defs: oracle diff.</summary>
    [Test] procedure DefsOracle;
    /// <summary>Nearest-first picks the NEAR copy (usednear survives).</summary>
    [Test] procedure NearestPicksNear;
    /// <summary>Nearest-first does not pick the FAR copy (usedfar absent).</summary>
    [Test] procedure NearestSkipsFar;
    /// <summary>shadow: length invariant.</summary>
    [Test] procedure ShadowLength;
    /// <summary>shadow: oracle diff.</summary>
    [Test] procedure ShadowOracle;
    /// <summary>Unresolvable include blanked 1:1 (length invariant, no throw).</summary>
    [Test] procedure UnresolvableBlankedOneToOne;
    /// <summary>Unresolvable: oracle diff.</summary>
    [Test] procedure UnresolvableOracle;
    /// <summary>--no-near-search does not find ../Common (var ok absent).</summary>
    [Test] procedure NoNearSearchStrict;
    /// <summary>--no-near-search: length invariant.</summary>
    [Test] procedure NoNearSearchLength;
  end;

implementation

uses
  System.SysUtils,
  DLT.Misc,
  DLT.Paths,
  DLT.WorkDir;

const
  MODE: array[0..1] of string = ('--include-mode', 'defines-only');

procedure TDLMiscIncludeResolveTest.OracleDiff(const pFile, pOut: string);
begin
  var Why: string;
  if not TMisc.OracleOk(Why) then
    Assert.Pass('SKIP: ' + Why);
  Assert.AreEqual(TMisc.Oracle(pFile, MODE, FWork), pOut, 'Pascal === JS');
end;

procedure TDLMiscIncludeResolveTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('incresolve');
  FEl:= TDLPaths.Repo('tests\preprocess\fixtures\incres\Source\uses_eldefs.pas');
  FDefs:= TDLPaths.Repo('tests\preprocess\fixtures\incres\Source\Sub\uses_defs.pas');
  FShadow:= TDLPaths.Repo('tests\preprocess\fixtures\incres\Source\uses_shadow.pas');
  FMissing:= TDLPaths.Repo('tests\preprocess\fixtures\incres\Source\Sub\uses_missing.pas');
  FOutEl:= TMisc.Pre(FEl, MODE, FWork);
  FOutDefs:= TMisc.Pre(FDefs, MODE, FWork);
  FOutShadow:= TMisc.Pre(FShadow, MODE, FWork);
  FOutMissing:= TMisc.Pre(FMissing, MODE, FWork);
  FOutStrict:= TMisc.Pre(FEl, ['--include-mode', 'defines-only', '--no-near-search'], FWork);
end;

procedure TDLMiscIncludeResolveTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLMiscIncludeResolveTest.ParentSubdirFound;
begin
  Assert.IsTrue(FOutEl.Contains('var ok'), 'var ok survives');
end;

procedure TDLMiscIncludeResolveTest.EldefsLength;  // dl:ok dunitx-test-without-assert@0f9b -- REVIEWED 2026-12-03 DTEST1b: the assertion runs inside the shared helper TMisc.SameLen
begin
  TMisc.SameLen(FEl, FOutEl, 'length');
end;

procedure TDLMiscIncludeResolveTest.EldefsOracle;
begin
  OracleDiff(FEl, FOutEl);
end;

procedure TDLMiscIncludeResolveTest.TwoLevelsUpFound;
begin
  Assert.IsTrue(FOutDefs.Contains('var ok2'), 'var ok2 survives');
end;

procedure TDLMiscIncludeResolveTest.DefsLength;  // dl:ok dunitx-test-without-assert@46a7 -- REVIEWED 2026-12-03 DTEST1b: the assertion runs inside the shared helper TMisc.SameLen
begin
  TMisc.SameLen(FDefs, FOutDefs, 'length');
end;

procedure TDLMiscIncludeResolveTest.DefsOracle;
begin
  OracleDiff(FDefs, FOutDefs);
end;

procedure TDLMiscIncludeResolveTest.NearestPicksNear;
begin
  Assert.IsTrue(FOutShadow.Contains('var usednear'), 'usednear survives');
end;

procedure TDLMiscIncludeResolveTest.NearestSkipsFar;
begin
  Assert.IsFalse(FOutShadow.Contains('var usedfar'), 'usedfar absent');
end;

procedure TDLMiscIncludeResolveTest.ShadowLength;  // dl:ok dunitx-test-without-assert@bd20 -- REVIEWED 2026-12-03 DTEST1b: the assertion runs inside the shared helper TMisc.SameLen
begin
  TMisc.SameLen(FShadow, FOutShadow, 'length');
end;

procedure TDLMiscIncludeResolveTest.ShadowOracle;
begin
  OracleDiff(FShadow, FOutShadow);
end;

procedure TDLMiscIncludeResolveTest.UnresolvableBlankedOneToOne;  // dl:ok dunitx-test-without-assert@e4fe -- REVIEWED 2026-12-03 DTEST1b: the assertion runs inside the shared helper TMisc.SameLen
begin
  TMisc.SameLen(FMissing, FOutMissing, 'length');
end;

procedure TDLMiscIncludeResolveTest.UnresolvableOracle;
begin
  OracleDiff(FMissing, FOutMissing);
end;

procedure TDLMiscIncludeResolveTest.NoNearSearchStrict;
begin
  Assert.IsFalse(FOutStrict.Contains('var ok'), '--no-near-search does NOT find ../Common (var ok absent)');
end;

procedure TDLMiscIncludeResolveTest.NoNearSearchLength;  // dl:ok dunitx-test-without-assert@47b0 -- REVIEWED 2026-12-03 DTEST1b: the assertion runs inside the shared helper TMisc.SameLen
begin
  TMisc.SameLen(FEl, FOutStrict, 'length');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLMiscIncludeResolveTest);

end.
