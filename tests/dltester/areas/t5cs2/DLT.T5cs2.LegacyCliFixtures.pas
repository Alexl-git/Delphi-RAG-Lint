unit DLT.T5cs2.LegacyCliFixtures;

/// <summary>Twin of the pure-CLI half of tests\run_legacy_cli_fixtures.ps1 (retired; the legacy .bat fixtures no driver ever called): 16 fixtures, one test each, run as the runner did: `cmd /c tests\fixtures\NAME.bat` with EXE = the lane engine, exit code 0 and no `FAIL...` line = pass (the runner looked at the exit code only, so T42_format could not fail there).</summary>
/// <remarks>16 tests (id = the fixture name). The fixtures write their DBs and outputs beside themselves (%~dp0), so the twin copies the top-level files of tests\fixtures into its own scratch tests\fixtures folder and runs the .bat files there. The 23 fixtures that compile a .dpr, run_phase1_e2e and the runner's registry / DCU / count guards are DLT.V260ps2610a.LegacyCompiled. The battery banners read the FIXTURES list below to know which .bat files are driven. The per-fixture timeout is the runner's 300 s. Category t5cs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_legacy_cli_fixtures.ps1 twin, the pure-CLI fixtures.</summary>
  [TestFixture]
  [Category('t5cs2')]
  TDLT5cs2LegacyCliFixturesTest = class
  strict private
    FWork: string;
  public
    /// <summary>Copies the top-level fixture files into the scratch tests\fixtures folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>One test per pure-CLI fixture: its .bat exits 0.</summary>
    /// <param name="pId">Fixture name (the .bat file name without extension).</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure LegacyFixture(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.Temp,
  DLT.T3s1.Common,
  DLT.T3s8.Common;

const
  FIXTURE_TIMEOUT_MS = 300000;

  FIXTURES: array[0..15] of string = (
    'T35_rename_dry', 'T36_rename_apply', 'T37_mcp_rename', 'T38_doc_stub',
    'T39_deadcode', 'T41_test_stub', 'T42_format', 'T42_outline',
    'T43_scanfilter', 'T44_lint_pack', 'T44_usages', 'T53_parser_error',
    'T56_lint_rules_v032', 'T60_workspace_index', 'T62_lint_rules_v035', 'T_resolve_uses');

procedure TDLT5cs2LegacyCliFixturesTest.SetupFixture;
begin
  FWork:= TDLTemp.NewTestDir('TDLT5cs2LegacyCliFixturesTest', 'fixtures');
  var Dst: string:= TPath.Combine(FWork, 'tests\fixtures');
  ForceDirectories(Dst);  // dl:ok ignored-must-use-result@78b3 -- REVIEWED 2026-12-07 DTEST5C-LINT: best-effort temp-dir create; the write that follows fails loudly if the directory is missing
  for var F in TDirectory.GetFiles(TDLPaths.Repo('tests\fixtures')) do
    TFile.Copy(F, TPath.Combine(Dst, TPath.GetFileName(F)), True);
end;

procedure TDLT5cs2LegacyCliFixturesTest.LegacyFixture(const pId: string);
begin
  var Bat: string:= TPath.Combine(FWork, 'tests\fixtures\' + pId + '.bat');
  Assert.IsTrue(TFile.Exists(Bat), 'fixture file missing: ' + pId);
  var Old: string:= TT3s8.SwapEnv('EXE', TT3.Exe);
  try
    var R: TDLProcResult:= TDLProcess.Run('cmd.exe', ['/c', Bat], FWork, FIXTURE_TIMEOUT_MS);
    var Detail: string:= 'exit=' + IntToStr(R.ExitCode);
    var M: TMatch:= TRegEx.Match(R.Both, '(?m)^FAIL[^\r\n]*');
    if M.Success then
      Detail:= M.Value;
    Assert.IsFalse(R.TimedOut, 'TIMEOUT after 300 s');
    Assert.AreEqual(0, R.ExitCode, Detail);
    Assert.IsFalse(M.Success, Detail); { T42_format prints its FAIL line and still exits 0 }
  finally
    TT3s8.SwapEnv('EXE', Old);
  end;
end;

initialization
  TC4Registry.Add('LegacyFixture', FIXTURES);
  TDUnitX.RegisterTestFixture(TDLT5cs2LegacyCliFixturesTest);

end.
