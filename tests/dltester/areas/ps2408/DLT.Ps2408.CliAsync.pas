unit DLT.Ps2408.CliAsync;

/// <summary>Twin of run_cli_async.ps1: builds tests\CliAsyncTests.dpr with the gated dcc64 and runs it twice (the default run, then `stoptimeout` in its own process); the runner's own checks are the build, an exit code and an "N passed, 0 failed" summary per run.</summary>
/// <remarks>The harness prints only its failures, so a check inside it has no line of its own: both twins read the same exit codes and summaries (the runner's labels), and a red run shows the harness's FAIL lines in the detail. The harness spawns its own exe in child mode inside a scratch folder named after its process id; the log folder is pointed into the build folder (DRAGLINT_PLUGIN_LOG_DIR). Build + 2 x (exit, summary) = 5 tests. Category ps2408.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cli_async.ps1 twin.</summary>
  [TestFixture]
  [Category('ps2408')]
  TDLPs2408CliAsyncTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds the harness once, runs both modes and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2408CliAsyncCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.T4e7.Common,
  DLT.Ps2408.Common;

const
  HARNESS_DPR = 'CliAsyncTests.dpr';
  FX_TAG = 'ps2408cliasync';
  ID_BUILD = 'harness builds (dcc64 -B)';
  ID_RC = 'default run exits 0';
  ID_SUM = 'default run prints "N passed, 0 failed"';
  ID_RC_STOP = 'stoptimeout run exits 0';
  ID_SUM_STOP = 'stoptimeout run prints "N passed, 0 failed"';
  TAIL_LINES = 6;

function Ids: TArray<string>;
begin
  Result:= [ID_BUILD, ID_RC, ID_SUM, ID_RC_STOP, ID_SUM_STOP];
end;

procedure TDLPs2408CliAsyncTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e7Fx:= TT4e7Fx.Create(FX_TAG);
  try
    var Exe: string;
    if not TPs2408.Build(FRec, Fx, ID_BUILD, HARNESS_DPR, TPs2408.Switches([]), Exe) then
    begin
      TT4e7.NotReached(FRec, Ids, 1, 'FATAL: harness exe not built (the runner exits 2)');
      Exit;
    end;
    var R: TDLProcResult:= TPs2408.RunExe(Exe, []);
    FRec.Add(ID_RC, R.ExitCode = 0, 'exit code ' + IntToStr(R.ExitCode) + '; ' + TT4e7.Tail(R.Both, TAIL_LINES));
    FRec.Add(ID_SUM, TPs2408.SummaryOk(R.Both), TT4e7.Tail(R.Both, TAIL_LINES));
    var S: TDLProcResult:= TPs2408.RunExe(Exe, ['stoptimeout']);
    FRec.Add(ID_RC_STOP, S.ExitCode = 0, 'exit code ' + IntToStr(S.ExitCode) + '; ' + TT4e7.Tail(S.Both, TAIL_LINES));
    FRec.Add(ID_SUM_STOP, TPs2408.SummaryOk(S.Both), TT4e7.Tail(S.Both, TAIL_LINES));
  finally
    Fx.Free;
  end;
end;

procedure TDLPs2408CliAsyncTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2408CliAsyncTest.TPs2408CliAsyncCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TPs2408CliAsyncCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLPs2408CliAsyncTest);

end.
