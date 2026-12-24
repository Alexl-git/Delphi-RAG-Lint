unit DLT.Ps2507.CastShutdown;

/// <summary>Twin of run_v1511_CAST_shutdown.ps1 (v1511 CAST B25): a narrow-param / redundant-cast PLAN run opens the control channel, so `shutdown --db &lt;its db&gt;` stops it with exit 1.</summary>
/// <remarks>Same checks as the runner: 'narrow-param' and 'redundant-cast' (one run each, retried every 0.5 s until an engine holds the DB, then 40 s for the run to end with exit 1) plus the runner's RESULT line = 3 tests. Inputs are the runner's parameters as environment variables: the engine is TDLPaths.EngineExe (DLTESTER_ENGINE_EXE), DL_PS2507_CAST_DB = a private COPY of a project DB, DL_PS2507_CAST_PROJECT = its .dproj. Missing or absent inputs SKIP (the runner's exit 77), as the runner never guesses a DB; a DB under a real index location is refused (TT4fDb.Guard). The shutdown is scoped to that one DB (never --all) and the run is the process this twin started (TDLAsyncProcess, killed with its job in the end), so no other engine is touched. Category ps2507.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_CAST_shutdown.ps1 twin.</summary>
  [TestFixture]
  [Category('ps2507')]
  TDLPs2507CastShutdownTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs both verbs once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2507CastShutdownCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4f.Common;

const
  ID_NARROW = 'narrow-param';
  ID_CAST = 'redundant-cast';
  ID_RESULT = 'RESULT';
  ENV_DB = 'DL_PS2507_CAST_DB';
  ENV_PROJECT = 'DL_PS2507_CAST_PROJECT';
  NO_ENGINE_TEXT = 'no running drag-lint engine';
  TRIES = 120;
  RETRY_MS = 500;
  SHUTDOWN_CALL_MS = 120000;
  STOP_WAIT_MS = 40000;
  EXIT_STOPPED = 1;

/// <summary>The runner's Test-One: starts the verb, sends `shutdown --db` until an engine holds the DB, then expects the run to end with exit 1.</summary>
/// <param name="pRec">Recorder.</param>
/// <param name="pId">Check id (the runner's Name).</param>
/// <param name="pWork">Working directory of both processes.</param>
/// <param name="pDb">The private DB copy.</param>
/// <param name="pArgs">The verb's argument list.</param>
/// <returns>True when the check passed.</returns>
function TestOne(pRec: TC4Rec; const pId, pWork, pDb: string; const pArgs: array of string): Boolean;
begin
  var Eng: string:= TDLPaths.EngineExe;
  var P: TDLAsyncProcess:= TDLAsyncProcess.Start(Eng, pArgs, pWork);
  try
    var Reached: Boolean:= False;
    var Said: string:= '';
    var I: Integer:= 0;
    while (I < TRIES) and P.Running do
    begin
      Said:= TDLProcess.Run(Eng, ['shutdown', '--db', pDb, '--wait', '30'], pWork, SHUTDOWN_CALL_MS).Both;
      if not Said.Contains(NO_ENGINE_TEXT) then
      begin
        Reached:= True;
        Break;
      end;
      Sleep(RETRY_MS);
      Inc(I);
    end;
    if not Reached then
    begin
      pRec.Add(pId, False, 'run ended before the shutdown could reach it (inconclusive: use a larger DB copy); SKIP is not PASS');
      Exit(False);
    end;
    var Stopped: Boolean:= P.WaitFor(STOP_WAIT_MS);
    Result:= Stopped and (P.ExitCode = EXIT_STOPPED);
    pRec.Add(pId, Result, 'stopped=' + BoolToStr(Stopped, True) + ' exit=' + (if Stopped then IntToStr(P.ExitCode) else 'running') + '; shutdown said: ' + Said.Trim);
  finally
    P.Kill;
    P.Free;
  end;
end;

procedure TDLPs2507CastShutdownTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Db: string:= GetEnvironmentVariable(ENV_DB);
  var Project: string:= GetEnvironmentVariable(ENV_PROJECT);
  var Eng: string:= TDLPaths.EngineExe;
  var Missing: string:= '';
  if (Eng = '') or not TFile.Exists(Eng) then
    Missing:= Missing + ' engine';
  if (Db = '') or not TFile.Exists(Db) then
    Missing:= Missing + ' ' + ENV_DB;
  if (Project = '') or not TFile.Exists(Project) then
    Missing:= Missing + ' ' + ENV_PROJECT;
  if Missing <> '' then
  begin
    var Why: string:= 'SKIP: needs an engine, ' + ENV_DB + ' (a private DB copy) and ' + ENV_PROJECT + ' (a .dproj); missing or not found:' + Missing;
    FRec.Add(ID_NARROW, True, Why);
    FRec.Add(ID_CAST, True, Why);
    FRec.Add(ID_RESULT, True, Why);
    Exit;
  end;
  TT4fDb.Guard(Db);
  var Fx: TC4Fx:= TC4Fx.Create('ps2507cast');
  try
    var Fails: Integer:= 0;
    if not TestOne(FRec, ID_NARROW, Fx.Work, Db, ['narrow-param', '--all', '--db', Db, '--project', Project, '--library-db', 'none']) then
      Inc(Fails);
    if not TestOne(FRec, ID_CAST, Fx.Work, Db, ['lint', '--fix', '--fix-rule', 'redundant-cast', '--db', Db, '--project', Project, '--library-db', 'none']) then
      Inc(Fails);
    FRec.Add(ID_RESULT, Fails = 0, IntToStr(Fails) + ' FAIL');
  finally
    Fx.Free;
  end;
end;

procedure TDLPs2507CastShutdownTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2507CastShutdownTest.TPs2507CastShutdownCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TPs2507CastShutdownCheck', [ID_NARROW, ID_CAST, ID_RESULT]);
  TDUnitX.RegisterTestFixture(TDLPs2507CastShutdownTest);

end.
