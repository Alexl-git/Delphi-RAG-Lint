unit DLT.T4fs14.IndexHalfreadGuard;

/// <summary>Twin of run_index_halfread_guard.ps1 (1.41 IDX-HALFREAD): a reader during a reindex sees the PREVIOUS COMPLETE state or is told an index run is writing. HR1: while `index --resolve-only` holds its calls pass open (test seam DRAGLINT_TEST_RESOLVE_DELAY_MS) a concurrent reader sampling every 200 ms never sees fewer resolved refs than before the run (at least 5 samples); HR2: the run ends 0 with the same resolved-ref count; HR3: a reader while `&lt;db&gt;.indexing.lock` is held prints the index-in-progress NOTE; HR4: positive control, no lock, no NOTE.</summary>
/// <remarks>Twin of run_index_halfread_guard.ps1; supersedes the t2f1 twin, which carried HR2-HR4 only. 4 checks, label for label. HR1 is the real concurrent test: a sampler thread spawns `sql --json` readers against the scratch DB every 200 ms for DelayMs + 2 s while the writer runs with the delay seam set (the seam is set process-wide, so the sampler's readers inherit it; the sql verb does not read it). The runner's in-process SQLite reads are those `sql` calls; its lock FileStream (DeleteOnClose, share none) is a CreateFile handle. Scratch DB only. Category t4fs14.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_halfread_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs14')]
  TDLT4fs14IndexHalfreadGuardTest = class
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
    procedure T1IndexHalfreadGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  Winapi.Windows,
  DLT.Process,
  DLT.UnderLoad,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs14.Common;

const
  DelayMs = 6000;
  SampleGapMs = 200;
  UnitCount = 4;
  MinSamples = 5;
  ResolveSeam = 'DRAGLINT_TEST_RESOLVE_DELAY_MS';
  CountSql = 'SELECT count(*) FROM refs WHERE symbol_id IS NOT NULL';

{ The number a one-cell sql --json answer carries, -1 when it does not parse. }
function CountOf(const pJson: string): Integer;
begin
  Result:= -1;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    if (V is TJSONObject) and (TJSONObject(V).GetValue('rows') is TJSONArray) then
    begin
      var Rows: TJSONArray:= TJSONArray(TJSONObject(V).GetValue('rows'));
      if (Rows.Count > 0) and (Rows.Items[0] is TJSONArray) then Result:= StrToIntDef(TJSONArray(Rows.Items[0]).Items[0].Value, -1);
    end;
  finally
    V.Free;
  end;
end;

{ Resolved of the runner. }
function Resolved(pFx: TC4Fx; const pDb: string): Integer;
begin
  Result:= CountOf(TT14.Sql(pFx, pDb, CountSql));
end;

procedure TDLT4fs14IndexHalfreadGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs14-halfread');
  var SavedSeam: string:= GetEnvironmentVariable(ResolveSeam);
  try
    for var I: Integer:= 1 to UnitCount do
    begin
      var J: Integer:= (if I < UnitCount then I + 1 else 1);
      Fx.Put(Format('src\HalfUnit%d.pas', [I]), Format('unit HalfUnit%d;'#10#10'interface'#10#10'procedure Work%d(A: Integer);'#10#10'implementation'#10#10'uses HalfUnit%d;'#10#10 +
        'procedure Work%d(A: Integer);'#10'begin'#10'  if A > 0 then begin Work%d(A - 1); Work%d(A - 1); end;'#10'end;'#10#10'end.'#10, [I, I, J, I, I, J]));
    end;
    var Src: string:= Fx.P('src');
    var Db: string:= TT4fDb.Guard(Fx.P('half.sqlite'));
    var First: TDLProcResult:= TT3.Go(Fx, ['index', Src, '--db', Db]);
    if First.ExitCode <> 0 then raise EInvalidOpException.Create('setup index failed: ' + First.Both);
    var R0: Integer:= Resolved(Fx, Db);
    if R0 <= 0 then raise EInvalidOpException.CreateFmt('setup resolved no refs (%d)', [R0]);

    // HR1/HR2: a reader sampled while the calls pass holds its transaction
    var Samples: TList<Integer>:= TList<Integer>.Create;
    try
      var Exe: string:= TT3.Exe;
      var Work: string:= Fx.Work;
      var V: TDLProcResult;
      { A sample counts when it ended before the engine did; the pass is held longer until there are enough of them. }
      HoldUntilSeen(DelayMs,  // dl:ok function-result-ignored@0000 -- REVIEWED 2026-12-27 TESTS311: HR1 asserts the number of samples
        function(pHoldMs: Integer): Boolean
        begin
          var Ended: Boolean:= False;
          var Sampler: TThread:= TThread.CreateAnonymousThread(
            procedure
            begin
              while not Ended do
              begin
                try
                  var N: Integer:= CountOf(TDLProcess.Run(Exe, ['sql', '--query', CountSql, '--db', Db, '--json'], Work).StdOut);
                  if (N >= 0) and not Ended then Samples.Add(N);
                except
                  // a reader that fails is skipped, as the runner's try/catch does; HR1 needs MinSamples that did not
                end;
                Sleep(SampleGapMs);
              end;
            end);
          Sampler.FreeOnTerminate:= False;
          Winapi.Windows.SetEnvironmentVariable(ResolveSeam, PChar(IntToStr(pHoldMs)));
          try
            Sampler.Start;
            V:= TT3.Go(Fx, ['index', Src, '--db', Db, '--resolve-only']);
          finally
            Winapi.Windows.SetEnvironmentVariable(ResolveSeam, if SavedSeam = '' then nil else PChar(SavedSeam));
            Ended:= True;
            Sampler.WaitFor;
            Sampler.Free;
          end;
          Result:= (V.ExitCode <> 0) or (Samples.Count >= MinSamples);
        end);
      var Min: Integer:= High(Integer);
      for var S: Integer in Samples do if S < Min then Min:= S;
      FRec.Add('HR1 a reader during the calls pass never sees fewer resolved refs than before',
        (Samples.Count >= MinSamples) and (Min >= R0), Format('before=%d min=%d samples=%d', [R0, Min, Samples.Count]));
      var R1: Integer:= Resolved(Fx, Db);
      FRec.Add('HR2 --resolve-only ends 0 with the same resolved-ref count', (V.ExitCode = 0) and (R1 = R0), Format('exit=%d before=%d after=%d', [V.ExitCode, R0, R1]));
    finally
      Samples.Free;
    end;

    // HR3/HR4: the in-progress NOTE
    var Lock: THandle:= CreateFile(PChar(Db + '.indexing.lock'), GENERIC_WRITE, 0, nil, OPEN_ALWAYS, FILE_FLAG_DELETE_ON_CLOSE, 0);
    var Q: TDLProcResult;
    try
      Q:= TT3.Go(Fx, ['query', '--name', 'Work1', '--db', Db]);
    finally
      if Lock <> INVALID_HANDLE_VALUE then CloseHandle(Lock);
    end;
    FRec.Add('HR3 a reader while the index lock is held says an index run is writing', (Q.ExitCode = 0) and TT14.Rx(Q.StdErr, 'an index run is writing'),
      'exit=' + IntToStr(Q.ExitCode) + ' err=' + Q.StdErr.Trim);
    var Q2: TDLProcResult:= TT3.Go(Fx, ['query', '--name', 'Work1', '--db', Db]);
    FRec.Add('HR4 positive control: no lock, no in-progress NOTE', (Q2.ExitCode = 0) and not TT14.Rx(Q2.StdErr, 'an index run is writing'), 'exit=' + IntToStr(Q2.ExitCode));
  finally
    if SavedSeam <> '' then Winapi.Windows.SetEnvironmentVariable(ResolveSeam, PChar(SavedSeam));
    Fx.Free;
  end;
end;

procedure TDLT4fs14IndexHalfreadGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs14IndexHalfreadGuardTest.T1IndexHalfreadGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1IndexHalfreadGuardCheck', ['HR1 a reader during the calls pass never sees fewer resolved refs than before', 'HR2 --resolve-only ends 0 with the same resolved-ref count',
    'HR3 a reader while the index lock is held says an index run is writing', 'HR4 positive control: no lock, no in-progress NOTE']);
  TDUnitX.RegisterTestFixture(TDLT4fs14IndexHalfreadGuardTest);

end.
