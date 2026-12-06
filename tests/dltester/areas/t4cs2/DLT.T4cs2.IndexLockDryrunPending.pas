unit DLT.T4cs2.IndexLockDryrunPending;

/// <summary>Twin of run_index_lock_dryrun_pending.ps1 (PR #7 review, 2026-10-30): two edges of the one-writer lock. A) `index --dry-run` writes nothing, so it must not take `&lt;db&gt;.indexing.lock`: with the lock held by another handle a plain index exits 2 ("another index run is writing", control), the dry run exits 0 and creates no database. B) a lock file whose delete is PENDING answers CreateFile with ACCESS_DENIED: with the delete never completed the run exits 2 naming a run that is "just finishing" (not "cannot create the lock file"); with the delete completing 300 ms after the engine started, the retry window carries the run to exit 0 (control).</summary>
/// <remarks>5 runner checks -> 5 tests, 1:1 (ids = the runner's Check names). The lock is held and the delete-pending state made through Win32 handles (DLT.T4cs2.Common T4HoldExclusive / T4PendingDelete); the timed control starts the engine on a background handle (TT4Proc) and completes the delete 300 ms later. Every other engine call is a SPAWNED engine. Category t4cs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_lock_dryrun_pending.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs2')]
  TDLT4cs2IndexLockDryrunPendingTest = class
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
    procedure T1LockDryrunCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4cs2.Common;

const
  ID_0 = '0. CONTROL: plain index exits 2 while the lock is held';
  ID_1 = '1. index --dry-run is not refused by the lock (exit 0)';
  ID_2 = '2. the dry run did not create the database';
  ID_3 = '3. pending delete: exit 2, says a run is finishing (not "cannot create")';
  ID_4 = '4. CONTROL: pending delete released in the retry window -> exit 0';
  RETRY_PROBE_MS = 300;
  RUN_LIMIT_MS = 120000;

procedure TDLT4cs2IndexLockDryrunPendingTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs2lockdry');
  try
    Fx.Put('p\Lock2.dpr', 'program Lock2;'#10'uses'#10'  ULock2 in ''ULock2.pas'';'#10'begin'#10'end.'#10);
    Fx.Put('p\ULock2.pas', 'unit ULock2;'#10'interface'#10'procedure Touch;'#10'implementation'#10'procedure Touch;'#10'begin'#10'end;'#10'end.'#10);
    var Dpr: string:= Fx.P('p\Lock2.dpr');
    var Db: string:= Fx.P('fresh.sqlite');
    var LockPath: string:= Db + '.indexing.lock';

    // A. another run holds the lock
    var Held: THandle:= T4HoldExclusive(LockPath);
    try
      var R0: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Dpr, '--db', Db]);
      FRec.Add(ID_0, (R0.ExitCode = 2) and C4Rx(R0.Both, 'another index run is writing'), 'exit=' + IntToStr(R0.ExitCode));
      var R1: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Dpr, '--db', Db, '--dry-run']);
      FRec.Add(ID_1, R1.ExitCode = 0, 'exit=' + IntToStr(R1.ExitCode) + ' ' + R1.Both);
      FRec.Add(ID_2, not TFile.Exists(Db), '');
    finally
      T4Release(Held);
      TFile.Delete(LockPath);
    end;

    // B. the lock file is being deleted
    var Pend: THandle:= T4PendingDelete(LockPath);
    try
      var R3: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Dpr, '--db', Db]);
      FRec.Add(ID_3, (R3.ExitCode = 2) and C4Rx(R3.Both, 'just finishing') and not C4Rx(R3.Both, 'cannot create the lock file'), 'exit=' + IntToStr(R3.ExitCode) + ' ' + R3.Both);
    finally
      T4Release(Pend);
    end;
    Pend:= T4PendingDelete(LockPath);
    var Proc: TT4Proc:= TT4Proc.Create(TT3.Exe, ['index', '--project', Dpr, '--db', Db], Fx.Work, Fx.P('o-b4.log'), Fx.P('o-b4.err'), []);
    try
      Sleep(RETRY_PROBE_MS);
      T4Release(Pend);
      if Proc.WaitMs(RUN_LIMIT_MS) then
        FRec.Add(ID_4, Proc.ExitCode = 0, 'exit=' + IntToStr(Proc.ExitCode))
      else
        FRec.Add(ID_4, False, 'killed after 120 s');
    finally
      Proc.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs2IndexLockDryrunPendingTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs2IndexLockDryrunPendingTest.T1LockDryrunCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LockDryrunCheck', [ID_0, ID_1, ID_2, ID_3, ID_4]);
  TDUnitX.RegisterTestFixture(TDLT4cs2IndexLockDryrunPendingTest);

end.
