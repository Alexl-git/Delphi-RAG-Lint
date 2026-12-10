unit DLT.T4fs15.StageStallGuard;

/// <summary>Twin of run_stage_stall_guard.ps1: a stage that stops moving says why; armed, it exits; a moving one is never stopped. The hold seam
/// DRAGLINT_TEST_RESOLVE_DELAY_MS is a stalled stage and DRAGLINT_TEST_BEAT_MOVES turns it into a slow one with a moving counter.</summary>
/// <remarks>Twin of run_stage_stall_guard.ps1. Six checks, S1..S6, each with the runner's own condition (exit code, case-insensitive reason-line match,
/// and the row fingerprint "refs count, call_edges count, integrity_check" equal to the one taken after the setup index). Scratch only: the runner's
/// three StallUnit files are indexed into a TC4Fx scratch DB, never a real one. Env seams are set on this process around each engine call and cleared
/// after it. Not thread-safe. Category T4fs15.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_stage_stall_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs15')]
  TDLT4fs15StageStallGuardTest = class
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
    procedure T1S15StageStallCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs8.Common;

const
  STALL_TIMEOUT_MS = 120000;
  ID_S1 = 'S1 a standing counter, not armed: reason line, exit 0, same rows';
  ID_S2 = 'S2 a standing counter, armed: STALLED, exit 8, and --resolve-only restores the rows';
  ID_S3 = 'S3 NO FALSE KILL: a moving counter over the limit runs to exit 0';
  ID_S4 = 'S4 a standing counter, armed, RAM critical: LOW MEMORY, exit 9, at a quarter of the limit';
  ID_S5 = 'S5 NO FALSE KILL: a moving counter short of RAM says so and runs to exit 0';
  ID_S6 = 'S6 the flag is accepted and a short hold is not stopped';
  STALL_UNITS = 3;
  EXIT_STALLED = 8;
  EXIT_LOWMEM = 9;

type
  TEnv = TArray<string>;

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

/// Mix of the runner: B overrides A by key.
function Mix(const pA, pB: TEnv): TEnv;
begin
  Result:= nil;
  for var E: string in pA do
  begin
    var Hit: Boolean:= False;
    for var F: string in pB do
      if SameText(F.Substring(0, F.IndexOf('=')), E.Substring(0, E.IndexOf('='))) then Hit:= True;
    if not Hit then Result:= Result + [E];
  end;
  Result:= Result + pB;
end;

function RunEnv(const pWork: string; const pArgs: array of string; const pEnv: TEnv; out pMs: Int64): TDLProcResult;
begin
  for var E: string in pEnv do
    SetEnvironmentVariable(PChar(E.Substring(0, E.IndexOf('='))), PChar(E.Substring(E.IndexOf('=') + 1)));
  try
    Result:= TDLProcess.Run(TT3.Exe, pArgs, pWork, STALL_TIMEOUT_MS);
    pMs:= Result.ElapsedMs;
  finally
    for var E: string in pEnv do
      SetEnvironmentVariable(PChar(E.Substring(0, E.IndexOf('='))), nil);
  end;
end;

function Counts(const pDb: string): string;
begin
  Result:= TS8Sql.Scalar(pDb, 'SELECT count(*) FROM refs WHERE symbol_id IS NOT NULL') + ' ' + TS8Sql.Scalar(pDb, 'SELECT count(*) FROM call_edges') + ' ' +
    TS8Sql.Scalar(pDb, 'PRAGMA integrity_check');
end;

procedure TDLT4fs15StageStallGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs15-stall');
  try
    var Src: string:= Fx.P('src');
    TDirectory.CreateDirectory(Src);
    for var I: Integer:= 1 to STALL_UNITS do
    begin
      var J: Integer:= (if I < STALL_UNITS then I + 1 else 1);
      var T: string:= Format('unit StallUnit%d;'#13#10#13#10'interface'#13#10#13#10'procedure Work%d(A: Integer);'#13#10#13#10'implementation'#13#10#13#10 +
        'uses StallUnit%d;'#13#10#13#10'procedure Work%d(A: Integer);'#13#10'begin'#13#10'  if A > 0 then begin Work%d(A - 1); Work%d(A - 1); end;'#13#10'end;'#13#10#13#10'end.'#13#10,
        [I, I, J, I, I, J]);
      TFile.WriteAllText(TPath.Combine(Src, Format('StallUnit%d.pas', [I])), T, TEncoding.ASCII);
    end;
    var Db: string:= TT4fDb.Guard(Fx.P('stall.sqlite'));
    var Ms: Int64;
    var First: TDLProcResult:= RunEnv(Fx.Work, ['index', Src, '--db', Db], nil, Ms);
    Assert.AreEqual(0, First.ExitCode, 'FATAL: setup index failed: ' + First.Both);
    var C0: string:= Counts(Db);
    var Idx: TArray<string>:= ['index', Src, '--db', Db, '--resolve-only'];
    var Fast: TEnv:= ['DRAGLINT_STAGE_HEARTBEAT_MS=50', 'DRAGLINT_STAGE_STALL_WARN_MS=300', 'DRAGLINT_TEST_RESOLVE_DELAY_MS=1500'];
    var Moves: TEnv:= ['DRAGLINT_TEST_BEAT_MOVES=1'];

    var S1: TDLProcResult:= RunEnv(Fx.Work, Idx, Fast, Ms);
    var Rows: string:= Counts(Db);
    FRec.Add(ID_S1, (S1.ExitCode = 0) and Rx(S1.Both, 'stage: calls -- NO PROGRESS for \d+ s at ') and (Counts(Db) = C0),
      'exit=' + IntToStr(S1.ExitCode) + ' rows=' + Rows);

    var S2: TDLProcResult:= RunEnv(Fx.Work, Idx, Mix(Fast, ['DRAGLINT_STAGE_STALL_EXIT_MS=500', 'DRAGLINT_TEST_RESOLVE_DELAY_MS=20000']), Ms);
    var S2Ms: Int64:= Ms;
    var After: TDLProcResult:= RunEnv(Fx.Work, Idx, nil, Ms);
    Rows:= Counts(Db);
    FRec.Add(ID_S2, (S2.ExitCode = EXIT_STALLED) and Rx(S2.Both, 'stage: calls -- STALLED: no progress') and (After.ExitCode = 0) and (Counts(Db) = C0),
      'exit=' + IntToStr(S2.ExitCode) + ' ms=' + IntToStr(S2Ms) + ' rerun=' + IntToStr(After.ExitCode) + ' rows=' + Rows);

    var S3: TDLProcResult:= RunEnv(Fx.Work, Idx, Mix(Mix(Fast, Moves), ['DRAGLINT_STAGE_STALL_EXIT_MS=100']), Ms);
    Rows:= Counts(Db);
    FRec.Add(ID_S3, (S3.ExitCode = 0) and not Rx(S3.Both, 'STALLED|stage: calls -- NO PROGRESS') and (Counts(Db) = C0),
      'exit=' + IntToStr(S3.ExitCode) + ' rows=' + Rows);

    var S4: TDLProcResult:= RunEnv(Fx.Work, Idx, Mix(Fast, ['DRAGLINT_STAGE_STALL_EXIT_MS=4000', 'DRAGLINT_TEST_AVAIL_PHYS_MB=100', 'DRAGLINT_TEST_RESOLVE_DELAY_MS=20000']), Ms);
    var S4Ms: Int64:= Ms;
    var Restore: TDLProcResult:= RunEnv(Fx.Work, Idx, nil, Ms);
    FRec.Add(ID_S4, (S4.ExitCode = EXIT_LOWMEM) and Rx(S4.Both, 'stage: calls -- LOW MEMORY: 100 MB free') and Rx(S4.Both, 'STALLED: no progress for 1 s') and
      (Restore.ExitCode = 0), 'exit=' + IntToStr(S4.ExitCode) + ' ms=' + IntToStr(S4Ms));

    var S5: TDLProcResult:= RunEnv(Fx.Work, Idx, Mix(Mix(Fast, Moves), ['DRAGLINT_STAGE_STALL_EXIT_MS=100', 'DRAGLINT_TEST_AVAIL_PHYS_MB=100']), Ms);
    Rows:= Counts(Db);
    FRec.Add(ID_S5, (S5.ExitCode = 0) and Rx(S5.Both, 'LOW MEMORY') and not Rx(S5.Both, 'STALLED') and (Counts(Db) = C0),
      'exit=' + IntToStr(S5.ExitCode) + ' rows=' + Rows);

    var S6: TDLProcResult:= RunEnv(Fx.Work, ['index', Src, '--db', Db, '--resolve-only', '--stall-exit-min', '1'], ['DRAGLINT_TEST_RESOLVE_DELAY_MS=500'], Ms);
    FRec.Add(ID_S6, S6.ExitCode = 0, 'exit=' + IntToStr(S6.ExitCode));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs15StageStallGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs15StageStallGuardTest.T1S15StageStallCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S15StageStallCheck', [ID_S1, ID_S2, ID_S3, ID_S4, ID_S5, ID_S6]);
  TDUnitX.RegisterTestFixture(TDLT4fs15StageStallGuardTest);

end.
