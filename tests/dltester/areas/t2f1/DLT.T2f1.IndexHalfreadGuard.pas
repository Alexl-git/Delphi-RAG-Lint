unit DLT.T2f1.IndexHalfreadGuard;

/// <summary>1.41 IDX-HALFREAD: a reader during a reindex sees the PREVIOUS COMPLETE state, or is told an index run is writing. HR1 while index --resolve-only holds
/// its calls pass open (the DRAGLINT_TEST_RESOLVE_DELAY_MS seam), a concurrent reader (a second thread sampling the resolved-ref count every 200 ms through the engine's
/// own sqlite3.dll) never sees fewer resolved refs than before the run; HR2 the run ends 0 with the same resolved-ref count; HR3 a reader while the
/// &lt;db&gt;.indexing.lock is held prints the "an index run is writing" NOTE; HR4 (positive control) without the lock no such NOTE.</summary>
/// <remarks>Check-for-check twin of tests\autotest\run_index_halfread_guard.ps1 (4 checks). The runner's setup failure is a FATAL exit; here it fails HR1 (the first check) with the setup detail. The reindex of HR1/HR2 is a SPAWNED engine process (the seam is an environment variable and the reader must run beside it). The reader checks (HR3, HR4) use a second database built by a plain index: in-process, the .indexing.lock of a folder scan (index dir --db) stays held until the tester exits (engine observation, see TWINNED.txt), so the lock is taken on a database built by index --project. Category t2f1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_halfread_guard.ps1 twin (HR2-HR4).</summary>
  [TestFixture]
  [Category('t2f1')]
  TDLT2f1IndexHalfreadGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the in-process part of the script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure F1HalfreadCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Winapi.Windows,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Process,
  DLT.UnderLoad,
  DLT.T3s1.Common,
  DLT.T4fs8.Common,
  DLT.T2f1.Common;

const
  UNIT_COUNT = 4;
  DELAY_MS = 6000;
  SAMPLE_MS = 200;
  MIN_SAMPLES = 5;
  RESOLVE_LIMIT_MS = 120000;
  SAMPLE_SQL = 'SELECT count(*) FROM refs WHERE symbol_id IS NOT NULL';

function Resolved(pFx: TC4Fx; const pDb: string): Integer;
begin
  Result:= -1;
  var C: TArray<string>:= TT2f.Col0(pFx, pDb, 'SELECT count(*) FROM refs WHERE symbol_id IS NOT NULL');
  if Length(C) = 1 then
    Result:= StrToIntDef(C[0], -1);
end;

procedure TDLT2f1IndexHalfreadGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2f1halfread');
  try
    for var I: Integer:= 1 to UNIT_COUNT do
    begin
      var J: Integer:= (if I < UNIT_COUNT then I + 1 else 1);
      Fx.Put(Format('src\HalfUnit%d.pas', [I]), Format('unit HalfUnit%d;'#10#10'interface'#10#10'procedure Work%d(A: Integer);'#10#10'implementation'#10#10 +
        'uses HalfUnit%d;'#10#10'procedure Work%d(A: Integer);'#10'begin'#10'  if A > 0 then begin Work%d(A - 1); Work%d(A - 1); end;'#10'end;'#10#10'end.'#10,
        [I, I, J, I, I, J]));
    end;
    var Db: string:= Fx.P('half.sqlite');
    var First: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Db]);
    var R0: Integer:= Resolved(Fx, Db);
    // HR1: a reader thread samples the resolved-ref count while a spawned index --resolve-only holds its calls pass open (the delay seam). A sample counts
    // when it ended before the engine did; the pass is held longer until there are enough of them.
    var Samples: TList<Integer>:= TList<Integer>.Create;
    var Resolve: TDLProcResult;
    HoldUntilSeen(DELAY_MS,  // dl:ok function-result-ignored@0000 -- REVIEWED 2026-12-27 TESTS311: HR1 asserts the number of samples
      function(pHoldMs: Integer): Boolean
      begin
        var Ended: Boolean:= False;
        var Reader: TThread:= TThread.CreateAnonymousThread(
          procedure  // dl:ok exception-escapes-thread@0487 -- REVIEWED 2026-12-18 INT2: test sampler thread, joined by Reader.WaitFor right after the spawn; its body only reads a scalar through StrToIntDef, and a lost sample shows as the HR1 assertion failing
          begin
            while not Ended do
            begin
              var N: Integer:= StrToIntDef(TS8Sql.Scalar(Db, SAMPLE_SQL), -1);
              if (N >= 0) and not Ended then Samples.Add(N);
              Sleep(SAMPLE_MS);
            end;
          end);
        Reader.FreeOnTerminate:= False;
        SetEnvironmentVariable('DRAGLINT_TEST_RESOLVE_DELAY_MS', PChar(IntToStr(pHoldMs)));
        try
          Reader.Start;
          Resolve:= TDLProcess.Run(TT3.Exe, ['index', Fx.P('src'), '--db', Db, '--resolve-only'], Fx.Work, pHoldMs + RESOLVE_LIMIT_MS);
        finally
          SetEnvironmentVariable('DRAGLINT_TEST_RESOLVE_DELAY_MS', nil);
          Ended:= True;
          Reader.WaitFor;
          Reader.Free;
        end;
        Result:= (Resolve.ExitCode <> 0) or (Samples.Count >= MIN_SAMPLES);
      end);
    var MinS: Integer:= MaxInt;
    for var S: Integer in Samples do
      if S < MinS then
        MinS:= S;
    FRec.Add('HR1', (First.Code = 0) and (R0 > 0) and (Samples.Count >= MIN_SAMPLES) and (MinS >= R0),
      Format('setup exit=%d before=%d min=%d samples=%d', [First.Code, R0, MinS, Samples.Count]));
    Samples.Free;
    var Db2: string:= Fx.P('half2.sqlite');
    Fx.Put('proj\Half.dpr', 'program Half;'#10'uses'#10'  HalfUnit1 in ''..\src\HalfUnit1.pas'','#10'  HalfUnit2 in ''..\src\HalfUnit2.pas'';'#10'begin'#10'end.'#10);
    Fx.Run(['index', '--project', Fx.P('proj\Half.dpr'), '--db', Db2]);
    var Lock: TFileStream:= TFileStream.Create(Db2 + '.indexing.lock', fmCreate or fmShareExclusive);
    var Q: TDLRunResult;
    try
      Q:= TT2f.Eng(Fx, ['query', '--name', 'Work1', '--db', Db2]);
    finally
      Lock.Free;
      { the engine's lock is DELETE_ON_CLOSE and vanishes with its holder; this planted one must too, or HR4
        still sees it (TAILS166-D: HR4 passed before 1.66 INPROC only because the note was once per PROCESS) }
      System.SysUtils.DeleteFile(Db2 + '.indexing.lock');
    end;
    FRec.Add('HR3', (Q.ExitCode = 0) and C4Rx(Q.StdErr, 'an index run is writing'), Format('exit=%d err=%s', [Q.ExitCode, Q.StdErr.Trim]));
    var Q2: TDLRunResult:= TT2f.Eng(Fx, ['query', '--name', 'Work1', '--db', Db2]);
    FRec.Add('HR4', (Q2.ExitCode = 0) and not C4Rx(Q2.StdErr, 'an index run is writing'), 'exit=' + IntToStr(Q2.ExitCode));
    var R1: Integer:= Resolved(Fx, Db);
    FRec.Add('HR2', (Resolve.ExitCode = 0) and (R1 = R0), Format('exit=%d before=%d after=%d', [Resolve.ExitCode, R0, R1]));
  finally
    Fx.Free;
  end;
end;

procedure TDLT2f1IndexHalfreadGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2f1IndexHalfreadGuardTest.F1HalfreadCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('F1HalfreadCheck', ['HR1', 'HR2', 'HR3', 'HR4']);
  TDUnitX.RegisterTestFixture(TDLT2f1IndexHalfreadGuardTest);

end.
