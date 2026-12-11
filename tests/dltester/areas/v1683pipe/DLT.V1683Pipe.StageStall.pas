unit DLT.V1683Pipe.StageStall;

/// <summary>Twin of run_stage_stall_guard.ps1: a stage that stops moving says why; armed, it exits; a moving one
/// is never stopped (S1 NO PROGRESS line / S2 STALLED exit 8 / S3 no false kill / S4 RAM critical exit 9 /
/// S5 moving + RAM critical / S6 --stall-exit-min).</summary>
/// <remarks>Same 6 checks as the runner (6 checks -> 6 tests). The engine is SPAWNED with the runner's
/// DRAGLINT_STAGE_* / DRAGLINT_TEST_* variables set for the child only; every run names the fixture's scratch
/// DB with an explicit --db. The runner's PRAGMA integrity_check is read through the sql verb. Category
/// v1683pipe.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_stage_stall_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('v1683pipe')]
  TDLV1683PipeStageStall = class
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
    procedure StageStallCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Variants,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.DApt,
  DLT.V1683Pipe.Common;

const
  EXIT_STALLED = 8;
  EXIT_LOW_MEMORY = 9;
  AVAIL_MB = 100;

{ The runner's $Fast hashtable. }
function Fast: TArray<string>;
begin
  Result:= ['DRAGLINT_STAGE_HEARTBEAT_MS=50', 'DRAGLINT_STAGE_STALL_WARN_MS=300', 'DRAGLINT_TEST_RESOLVE_DELAY_MS=1500'];
end;

{ The runner's Counts: referenced refs, call edges, integrity_check (FireDAC: the sql verb refuses PRAGMA). }
function Counts(const pDb: string): string;
begin
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDb;
    C.LoginPrompt:= False;
    C.Open;
    Result:= VarToStr(C.ExecSQLScalar('SELECT count(*) FROM refs WHERE symbol_id IS NOT NULL')) + ' ' +
      VarToStr(C.ExecSQLScalar('SELECT count(*) FROM call_edges')) + ' ' + VarToStr(C.ExecSQLScalar('PRAGMA integrity_check'));
    C.Close;
  finally
    C.Free;
  end;
end;

procedure TDLV1683PipeStageStall.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v1683stagestall');
  try
    for var I: Integer:= 1 to 3 do  // dl:ok magic-literal@e71a -- REVIEWED 2026-12-10 v1683 PIPE: expected value copied from the runner's check (exit code / limit)
    begin
      var J: Integer:= (if I < 3 then I + 1 else 1);  // dl:ok magic-literal@9147 -- REVIEWED 2026-12-10 v1683 PIPE: expected value copied from the runner's check (exit code / limit)
      var N: string:= IntToStr(I);
      var K: string:= IntToStr(J);
      Fx.Put('src\StallUnit' + N + '.pas', 'unit StallUnit' + N + ';'#13#10#13#10'interface'#13#10#13#10'procedure Work' + N + '(A: Integer);'#13#10#13#10 +
        'implementation'#13#10#13#10'uses StallUnit' + K + ';'#13#10#13#10'procedure Work' + N + '(A: Integer);'#13#10'begin'#13#10 +
        '  if A > 0 then begin Work' + N + '(A - 1); Work' + K + '(A - 1); end;'#13#10'end;'#13#10#13#10'end.'#13#10);
    end;
    var Src: string:= Fx.P('src');
    var Db: string:= Fx.P('stall.sqlite');
    var First: TPipeRes:= TPipe.Go(Fx.Work, ['index', Src, '--db', Db], []);
    if First.Code <> 0 then
      raise EInOutError.Create('setup index failed: ' + First.Both);
    var C0: string:= Counts(Db);
    var Idx: TArray<string>:= ['index', Src, '--db', Db, '--resolve-only'];

    var S1: TPipeRes:= TPipe.Go(Fx.Work, Idx, Fast);
    FRec.Add('S1 a standing counter, not armed: reason line, exit 0, same rows', (S1.Code = 0) and TPipe.M(S1.Both, 'stage: calls -- NO PROGRESS for \d+ s at ') and (Counts(Db) = C0), Format('exit=%d rows=%s', [S1.Code, Counts(Db)]));

    var S2: TPipeRes:= TPipe.Go(Fx.Work, Idx, ['DRAGLINT_STAGE_HEARTBEAT_MS=50', 'DRAGLINT_STAGE_STALL_WARN_MS=300', 'DRAGLINT_STAGE_STALL_EXIT_MS=500', 'DRAGLINT_TEST_RESOLVE_DELAY_MS=20000']);
    var After: TPipeRes:= TPipe.Go(Fx.Work, Idx, []);
    FRec.Add('S2 a standing counter, armed: STALLED, exit 8, and --resolve-only restores the rows', (S2.Code = EXIT_STALLED) and TPipe.M(S2.Both, 'stage: calls -- STALLED: no progress') and (After.Code = 0) and (Counts(Db) = C0), Format('exit=%d ms=%d rerun=%d rows=%s', [S2.Code, S2.Ms, After.Code, Counts(Db)]));

    var S3: TPipeRes:= TPipe.Go(Fx.Work, Idx, Fast + ['DRAGLINT_TEST_BEAT_MOVES=1', 'DRAGLINT_STAGE_STALL_EXIT_MS=600']);
    FRec.Add('S3 NO FALSE KILL: a moving counter over the limit runs to exit 0', (S3.Code = 0) and not TPipe.M(S3.Both, 'STALLED|stage: calls -- NO PROGRESS') and (Counts(Db) = C0), Format('exit=%d rows=%s', [S3.Code, Counts(Db)]));

    var S4: TPipeRes:= TPipe.Go(Fx.Work, Idx, ['DRAGLINT_STAGE_HEARTBEAT_MS=50', 'DRAGLINT_STAGE_STALL_WARN_MS=300', 'DRAGLINT_STAGE_STALL_EXIT_MS=4000', 'DRAGLINT_TEST_AVAIL_PHYS_MB=' + IntToStr(AVAIL_MB) + '', 'DRAGLINT_TEST_RESOLVE_DELAY_MS=20000']);
    var Restore: TPipeRes:= TPipe.Go(Fx.Work, Idx, []);
    FRec.Add('S4 a standing counter, armed, RAM critical: LOW MEMORY, exit 9, at a quarter of the limit', (S4.Code = EXIT_LOW_MEMORY) and TPipe.M(S4.Both, 'stage: calls -- LOW MEMORY: ' + IntToStr(AVAIL_MB) + ' MB free') and TPipe.M(S4.Both, 'STALLED: no progress for 1 s') and (Restore.Code = 0), Format('exit=%d ms=%d', [S4.Code, S4.Ms]));

    var S5: TPipeRes:= TPipe.Go(Fx.Work, Idx, Fast + ['DRAGLINT_TEST_BEAT_MOVES=1', 'DRAGLINT_STAGE_STALL_EXIT_MS=600', 'DRAGLINT_TEST_AVAIL_PHYS_MB=' + IntToStr(AVAIL_MB) + '']);
    FRec.Add('S5 NO FALSE KILL: a moving counter short of RAM says so and runs to exit 0', (S5.Code = 0) and TPipe.M(S5.Both, 'LOW MEMORY') and not TPipe.M(S5.Both, 'STALLED') and (Counts(Db) = C0), Format('exit=%d rows=%s', [S5.Code, Counts(Db)]));

    var S6: TPipeRes:= TPipe.Go(Fx.Work, Idx + ['--stall-exit-min', '1'], ['DRAGLINT_TEST_RESOLVE_DELAY_MS=500']);
    FRec.Add('S6 the flag is accepted and a short hold is not stopped', S6.Code = 0, Format('exit=%d', [S6.Code]));
  finally
    Fx.Free;
  end;
end;

procedure TDLV1683PipeStageStall.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV1683PipeStageStall.StageStallCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('StageStallCheck', ['S1 a standing counter, not armed: reason line, exit 0, same rows', 'S2 a standing counter, armed: STALLED, exit 8, and --resolve-only restores the rows',
    'S3 NO FALSE KILL: a moving counter over the limit runs to exit 0', 'S4 a standing counter, armed, RAM critical: LOW MEMORY, exit 9, at a quarter of the limit',
    'S5 NO FALSE KILL: a moving counter short of RAM says so and runs to exit 0', 'S6 the flag is accepted and a short hold is not stopped']);
  TDUnitX.RegisterTestFixture(TDLV1683PipeStageStall);

end.