unit DLT.V170fixr1.SectionFail;

/// <summary>1.70 lane FIXR1: an `index --all` section that raises must end the process with a non-zero exit code,
/// even when closing its database hangs -- the Win64 library run printed "ERROR building section" and then sat idle
/// for 40 minutes at 0 % CPU.</summary>
/// <remarks>Spawns the engine (TDLPaths.EngineExe) with the test seams DRAGLINT_TEST_SECTION_RAISE,
/// DRAGLINT_TEST_SECTION_RELEASE_HANG_MS and DRAGLINT_TEST_SECTION_RELEASE_GRACE_MS on a one-section config in a
/// scratch folder. P* = control, X* = the contract (RED before the lane). Category v170fixr1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.Process;

type
  /// <summary>Exit of `index --all` when its section raises.</summary>
  [TestFixture]
  [Category('v170fixr1')]
  TDLV170SectionFailTest = class
  strict private
    FFx: TC4Fx;
    function RunAll(const pHangMs: string): TDLProcResult;
  public
    /// <summary>Copies the fixr1 fixture and writes a one-section config.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>P1: the section raises, the close does not hang: the run reports the error and exits non-zero.</summary>
    [Test] procedure S1_P1_RaiseExitsNonZero;
    /// <summary>X1: the section raises AND its close hangs: the process still exits non-zero after the grace,
    /// long before the hang would end.</summary>
    [Test] procedure S1_X1_HungCloseStillExits;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.Paths;

const
  FIXTURE_DIR  = 'tests\fixtures\v170\fixr1';
  SECTION      = 'FixR1Fail';
  ENV_RAISE    = 'DRAGLINT_TEST_SECTION_RAISE';
  ENV_HANG     = 'DRAGLINT_TEST_SECTION_RELEASE_HANG_MS';
  ENV_GRACE    = 'DRAGLINT_TEST_SECTION_RELEASE_GRACE_MS';
  GRACE_MS     = '3000';
  HANG_MS      = '600000';    { ten minutes: far past the test's limit }
  NO_HANG      = '0';
  RUN_LIMIT_MS = 120000;      { the spawned run's hard limit }
  WITHIN_MS    = 60000;       { the grace plus start-up must end well inside this }
  CONFIG_JSON  = '{"settings":{"currentProjectsIndexing":"perProject"},"indexes":{"outDir":"%s","sections":[' +
                 '{"name":"%s","db":"%s","include":"%s"}]}}';

function JsonPath(const pPath: string): string;
begin
  Result:= pPath.Replace('\', '\\');
end;

procedure TDLV170SectionFailTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v170fixr1s');
  FFx.CopyFixture(FIXTURE_DIR, 'src');
  TFile.WriteAllText(FFx.P('cfg.json'), Format(CONFIG_JSON, [JsonPath(FFx.Work), SECTION, JsonPath(FFx.P('fail.sqlite')),
    JsonPath(FFx.P('src'))]), TEncoding.ASCII);
end;

procedure TDLV170SectionFailTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

{ index --all of the one section, with the raise seam on and the close hang set to pHangMs. }
function TDLV170SectionFailTest.RunAll(const pHangMs: string): TDLProcResult;
begin
  SetEnvironmentVariable(ENV_RAISE, '1');
  SetEnvironmentVariable(ENV_HANG, PChar(pHangMs));
  SetEnvironmentVariable(ENV_GRACE, GRACE_MS);
  try
    Result:= TDLProcess.Run(TDLPaths.EngineExe, ['index', '--all', '--config', FFx.P('cfg.json'), '--only', SECTION,
      '--jobs', '1'], FFx.Work, RUN_LIMIT_MS);
  finally
    SetEnvironmentVariable(ENV_RAISE, nil);
    SetEnvironmentVariable(ENV_HANG, nil);
    SetEnvironmentVariable(ENV_GRACE, nil);
  end;
end;

procedure TDLV170SectionFailTest.S1_P1_RaiseExitsNonZero;
begin
  var R: TDLProcResult:= RunAll(NO_HANG);
  Assert.IsFalse(R.TimedOut, 'timed out');
  Assert.AreNotEqual(0, R.ExitCode, 'exit code; stderr: ' + R.StdErr);
  Assert.Contains(R.StdErr, 'ERROR building section ' + SECTION);
end;

procedure TDLV170SectionFailTest.S1_X1_HungCloseStillExits;
begin
  var R: TDLProcResult:= RunAll(HANG_MS);
  Assert.IsFalse(R.TimedOut, Format('timed out after %d ms; stderr: %s', [R.ElapsedMs, R.StdErr]));
  Assert.IsTrue(R.ElapsedMs < WITHIN_MS, Format('took %d ms', [R.ElapsedMs]));
  Assert.AreNotEqual(0, R.ExitCode, 'exit code');
  Assert.Contains(R.StdErr, 'could not close its database');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170SectionFailTest);

end.