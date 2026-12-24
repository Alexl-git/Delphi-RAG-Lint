unit DLT.Ps2602a.SeedLive;

/// <summary>Twin of run_repo_cli_seed_live.ps1: `repo seed-fb` / `refresh-schema` against a live Firebird 4. S1 dry run writes nothing, S2 --apply fills fields + datasets and records source_database, S3 a filled repository is refused, S4 / S4b refresh-schema dry run and --apply keep the field count, S5 no engine output holds the password.</summary>
/// <remarks>6 runner checks -> 6 tests, 1:1. The database is always a scratch one made from tests\fixtures\fieldrepo\fbscratch\schema.sql (DLT.FbScratch); DL_TEST_FB_CONNECTION, which the runner honoured, is not read. SKIP only without an installed Firebird 4. Category ps2602a.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_repo_cli_seed_live.ps1 twin.</summary>
  [TestFixture]  // dl:ok middle-man@5893 -- REVIEWED 2026-12-23 PS26-02A: DLTester twin house shape (TC4Rec recorder + TestCaseProvider): the fixture forwards to the recorder by design
  [Category('ps2602a')]
  TDLPs2602aSeedLiveTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    /// <exception cref="EDLFbScratch">Firebird 4 is installed but the scratch database could not be created.</exception>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check name, as the runner prints it.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2602aSeedLiveCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.FbScratch,
  DLT.Process,
  DLT.Ps2602a.Common;

const
  T_FIELDS = 'DL_FIELDS_INFO';
  REPO_FILE = 'seed.dlrepo';
  SEED = 'seed-fb';
  REFRESH = 'refresh-schema';
  APPLY = '--apply';
  CHECKS: array[0..5] of string = (
    'S1 seed-fb --dry-run -> exit 0, nothing written',
    'S2 seed-fb -> exit 0, fields + datasets filled, source_database set',
    'S3 seed-fb on a filled repo -> exit 1, counts unchanged',
    'S4 refresh-schema --dry-run -> exit 0, counts unchanged',
    'S4b refresh-schema -> exit 0, field count unchanged',
    'S5 the password never appears in any output');

/// <summary>One engine call against the scratch database, judged by its exit code and the field count it leaves.</summary>
/// <param name="pLive">The twin run.</param>
/// <param name="pArgs">The `repo` sub-verb and its extra flags.</param>
/// <param name="pExit">Expected exit code.</param>
/// <param name="pFields">Expected DL_FIELDS_INFO rows afterwards.</param>
/// <param name="pRun">Receives the engine result.</param>
/// <returns>True when both match.</returns>
function Step(pLive: TFbLive; const pArgs: array of string; pExit, pFields: Integer; out pRun: TDLProcResult): Boolean;
begin
  var Args: TArray<string>:= [];
  for var A: string in pArgs do
    Args:= Args + [A];
  pRun:= pLive.Repo(Args + ['--connection', pLive.Connection, '--repo', pLive.P(REPO_FILE)]);
  var Count: Integer:= pLive.Rows(pLive.P(REPO_FILE), T_FIELDS);
  Result:= (pRun.ExitCode = pExit) and (Count = pFields);
end;

/// <summary>Step + one recorded check.</summary>
procedure CheckStep(pRec: TC4Rec; pLive: TFbLive; const pId: string; const pArgs: array of string; pExit, pFields: Integer);
begin
  var R: TDLProcResult;
  var Ok: Boolean:= Step(pLive, pArgs, pExit, pFields, R);
  pRec.Add(pId, Ok, R.ExitCode.ToString + ': ' + R.Both);
end;

procedure Script(pRec: TC4Rec);
begin
  var L: TFbLive:= TFbLive.Create('ps2602aseed', 'tests\fixtures\fieldrepo\fbscratch\schema.sql');
  try
    var Path: string:= L.P(REPO_FILE);
    L.Repo(['init', '--repo', Path]);
    var Dry: TDLProcResult;
    var DryOk: Boolean:= Step(L, [SEED], 0, 0, Dry);
    pRec.Add(CHECKS[0], DryOk and Dry.StdOut.Contains('dry run'), Dry.ExitCode.ToString + ': ' + Dry.Both);
    var Seeded: TDLProcResult:= L.Repo([SEED, '--connection', L.Connection, '--repo', Path, APPLY]);
    var Fields: Integer:= L.Rows(Path, T_FIELDS);
    var Datasets: Integer:= L.Rows(Path, 'DL_DATASETS_INFO');
    var Source: string:= L.Meta(Path, 'source_database');
    pRec.Add(CHECKS[1], (Seeded.ExitCode = 0) and (Fields > 0) and (Datasets > 0) and (Source <> ''), Seeded.ExitCode.ToString + ': ' + Seeded.Both);
    CheckStep(pRec, L, CHECKS[2], [SEED, APPLY], 1, Fields);
    CheckStep(pRec, L, CHECKS[3], [REFRESH], 0, Fields);
    CheckStep(pRec, L, CHECKS[4], [REFRESH, APPLY], 0, Fields);
    var Output: string:= L.AllOutput;
    pRec.Add(CHECKS[5], not Output.Contains(FB_SCRATCH_PASSWORD), 'an engine output holds the password');
  finally
    L.Free;
  end;
end;
procedure TDLPs2602aSeedLiveTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  RunFbLive(FRec, CHECKS, Script);
end;

procedure TDLPs2602aSeedLiveTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2602aSeedLiveTest.TPs2602aSeedLiveCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TPs2602aSeedLiveCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLPs2602aSeedLiveTest);

end.