unit DLT.T4cs2.IndexLockReleasedBeforeWarm;

/// <summary>Twin of run_index_lock_released_before_warm.ps1 (whole-branch review, 1.39): the one-writer lock is given back when the WRITES end, not when the process exits. `index --project` holds `&lt;db&gt;.indexing.lock` and then (default `--rule-cache-warm wait`) warms the rule cache in the same process, which only reads. The test hook DRAGLINT_TEST_WARM_DELAY_MS stretches that warm to 20 s; inside the window the lock file must be gone while run A still runs, a second `index` on the same DB must exit 0 (not 2), and run A itself ends with exit 0.</summary>
/// <remarks>4 runner checks -> 4 tests, 1:1 (ids = the runner's Check names). Run A is a background child (TT4Proc) with the hook in ITS environment block only (this process's environment is never touched) and a Job Object that kills it at the end of the fixture even when a check raises; run B is a spawned engine. Category t4cs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_lock_released_before_warm.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs2')]
  TDLT4cs2IndexLockReleasedBeforeWarmTest = class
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
    procedure T1LockWarmCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4cs2.Common;

const
  ID_0 = '0. CONTROL: run A is still in its warm window during the checks';
  ID_1 = '1. the lock file is gone while A is still warming';
  ID_2 = '2. a second index on the same database exits 0 (not 2)';
  ID_3 = '3. CONTROL: run A ends with exit 0';
  WARM_DELAY_ENV = 'DRAGLINT_TEST_WARM_DELAY_MS=20000';
  WATCH_LIMIT_MS = 15000;
  WATCH_STEP_MS = 100;
  A_END_LIMIT_MS = 90000;

procedure TDLT4cs2IndexLockReleasedBeforeWarmTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs2lockwarm');
  try
    Fx.Put('p\Warm.dpr', 'program Warm;'#10'uses'#10'  UWarm in ''UWarm.pas'';'#10'begin'#10'end.'#10);
    Fx.Put('p\UWarm.pas', 'unit UWarm;'#10'interface'#10'procedure Touch;'#10'implementation'#10'procedure Touch;'#10'begin'#10'end;'#10'end.'#10);
    var Dpr: string:= Fx.P('p\Warm.dpr');
    var Db: string:= Fx.P('warm.sqlite');
    var LockPath: string:= Db + '.indexing.lock';
    // run A: index, then a 20 s pause before the wait-mode warm
    var A: TT4Proc:= TT4Proc.Create(TT3.Exe, ['index', '--project', Dpr, '--db', Db, '--rule-cache-warm', 'wait'], Fx.Work, Fx.P('a.out'), Fx.P('a.err'), [WARM_DELAY_ENV]);
    try
      var SawLock: Boolean:= False;
      var Released: Boolean:= False;
      var Waited: Integer:= 0;
      while (Waited < WATCH_LIMIT_MS) and not A.HasExited do
      begin
        if TFile.Exists(LockPath) then
          SawLock:= True
        else if TFile.Exists(Db) then
        begin
          Released:= True;
          Break;
        end;
        Sleep(WATCH_STEP_MS);
        Inc(Waited, WATCH_STEP_MS);
      end;
      var AliveAtCheck: Boolean:= not A.HasExited;
      var B: TDLProcResult:= Default(TDLProcResult);
      var BRan: Boolean:= False;
      if AliveAtCheck then
      begin
        B:= TT3.Go(Fx, ['index', '--project', Dpr, '--db', Db, '--rule-cache-warm', 'off']);
        BRan:= True;
      end;
      var AliveAfterB: Boolean:= not A.HasExited;
      FRec.Add(ID_0, AliveAtCheck and AliveAfterB, 'alive at check=' + BoolToStr(AliveAtCheck, True) + ', after B=' + BoolToStr(AliveAfterB, True));
      FRec.Add(ID_1, Released and AliveAtCheck, 'sawLock=' + BoolToStr(SawLock, True) + ' released=' + BoolToStr(Released, True));
      FRec.Add(ID_2, BRan and (B.ExitCode = 0), 'exit=' + (if BRan then IntToStr(B.ExitCode) else 'not run') + ' ' + (if BRan and (B.ExitCode <> 0) then B.Both.Trim else ''));
      var Ended: Boolean:= A.WaitMs(A_END_LIMIT_MS);
      FRec.Add(ID_3, Ended and (A.ExitCode = 0), 'exit=' + (if Ended then IntToStr(A.ExitCode) else 'run A did not end in 90 s'));
    finally
      A.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs2IndexLockReleasedBeforeWarmTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs2IndexLockReleasedBeforeWarmTest.T1LockWarmCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LockWarmCheck', [ID_0, ID_1, ID_2, ID_3]);
  TDUnitX.RegisterTestFixture(TDLT4cs2IndexLockReleasedBeforeWarmTest);

end.
