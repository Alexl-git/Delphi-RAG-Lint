unit DLT.T4cs6.Q15ren;

/// <summary>Twin of run_v152_Q15REN.ps1 (lane Q15REN, 1.52, owner Q15 / DLStopNow): the engine verb `shutdown` is renamed `stop-now`; `shutdown` stays as a hidden alias. --help lists stop-now and not shutdown as a verb line; `stop-now --dry-run` and `shutdown --dry-run` both exit 0 and neither says unknown; `stop-now --help` is the verb help; build\stage-engine.ps1 and build\pack-lint-release.ps1 call stop-now and no longer the shutdown verb.</summary>
/// <remarks>10 runner checks -> 10 tests, 1:1 (ids = the runner Check names). Only a dry run is ever sent: the twin never stands a real engine down. The two build scripts are read from the repo (read only). Category t4cs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_Q15REN.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs6')]
  TDLT4cs6Q15renTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T4cs6Q15_Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4cs6.Common;

const
  ID_HELP_STOPNOW = 'help lists stop-now';
  ID_HELP_NOSHUTDOWN = 'help does not list shutdown as a verb';
  ID_DRY_STOPNOW = 'stop-now --dry-run exits 0';
  ID_DRY_SHUTDOWN = 'shutdown --dry-run (alias) exits 0';
  ID_NOT_UNKNOWN = 'neither says unknown command';
  ID_VERB_HELP = 'stop-now --help is the verb help';
  ID_STAGE_USES = 'build\stage-engine.ps1 uses stop-now';
  ID_STAGE_NOCALL = 'build\stage-engine.ps1 no longer calls shutdown verb';
  ID_PACK_USES = 'build\pack-lint-release.ps1 uses stop-now';
  ID_PACK_NOCALL = 'build\pack-lint-release.ps1 no longer calls shutdown verb';
  SHUTDOWN_CALL_RE = '(?m)^[^#'#13#10']*\bshutdown\s+@|drag-lint shutdown';

procedure TDLT4cs6Q15renTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs6q15ren');
  try
    var Help: string:= TT3.Go(Fx, ['--help']).Both;
    FRec.Add(ID_HELP_STOPNOW, TT4cs6.Rx(Help, '(?m)^\s*drag-lint stop-now\b'), 'no stop-now verb line');
    FRec.Add(ID_HELP_NOSHUTDOWN, not TT4cs6.Rx(Help, '(?m)^\s*drag-lint shutdown\b'), 'shutdown still listed');
    var A: TDLProcResult:= TT3.Go(Fx, ['stop-now', '--dry-run']);
    var B: TDLProcResult:= TT3.Go(Fx, ['shutdown', '--dry-run']);
    FRec.Add(ID_DRY_STOPNOW, A.ExitCode = 0, 'exit=' + IntToStr(A.ExitCode) + ' out=' + A.Both);
    FRec.Add(ID_DRY_SHUTDOWN, B.ExitCode = 0, 'exit=' + IntToStr(B.ExitCode) + ' out=' + B.Both);
    FRec.Add(ID_NOT_UNKNOWN, not TT4cs6.Rx(A.Both + B.Both, 'unknown|unrecognized'), A.Both + ' ' + B.Both);
    var Ha: string:= TT3.Go(Fx, ['stop-now', '--help']).Both;
    FRec.Add(ID_VERB_HELP, TT4cs6.Rx(Ha, 'drag-lint stop-now') and TT4cs6.Rx(Ha, 'NAMED PIPE'), Ha);
    var Stage: string:= TFile.ReadAllText(TDLPaths.Repo('build\stage-engine.ps1'));
    FRec.Add(ID_STAGE_USES, TT4cs6.Rx(Stage, 'stop-now'), 'no stop-now');
    FRec.Add(ID_STAGE_NOCALL, not TT4cs6.Rx(Stage, SHUTDOWN_CALL_RE), 'calls shutdown');
    var Pack: string:= TFile.ReadAllText(TDLPaths.Repo('build\pack-lint-release.ps1'));
    FRec.Add(ID_PACK_USES, TT4cs6.Rx(Pack, 'stop-now'), 'no stop-now');
    FRec.Add(ID_PACK_NOCALL, not TT4cs6.Rx(Pack, SHUTDOWN_CALL_RE), 'calls shutdown');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs6Q15renTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs6Q15renTest.T4cs6Q15_Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4cs6Q15_Check', [
    ID_HELP_STOPNOW,
    ID_HELP_NOSHUTDOWN,
    ID_DRY_STOPNOW,
    ID_DRY_SHUTDOWN,
    ID_NOT_UNKNOWN,
    ID_VERB_HELP,
    ID_STAGE_USES,
    ID_STAGE_NOCALL,
    ID_PACK_USES,
    ID_PACK_NOCALL]);
  TDUnitX.RegisterTestFixture(TDLT4cs6Q15renTest);

end.
