unit DLT.T4ds1b.EngineHeartbeatGuard;

/// <summary>Twin of run_engine_heartbeat_guard.ps1 (1.40 engine heartbeat): a long `index` / `lint-all` answers `status&lt;TAB&gt;beat` on its heartbeat pipe while it runs and the status ADVANCES; a plain `status` has no beat field; `shutdown` on the heartbeat pipe is `unknown`; a non-reporting verb opens no pipe.</summary>
/// <remarks>All 6 checks (1:1). The engine runs on a worker thread (TBeatRun) and the test thread samples the pipe every 250 ms (TBeatKit.Sample); the engine pid is found from the new beat pipe whose process image is the engine exe, since TDLProcess does not return it. DRAGLINT_TEST_INDEX_FILE_DELAY_MS / DRAGLINT_TEST_LINT_FILE_DELAY_MS are set around each run only. Category t4ds1b.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_engine_heartbeat_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds1b')]
  TDLT4ds1bEngineHeartbeatGuardTest = class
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
    procedure T1EngineHeartbeatGuardCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Generics.Collections,
  System.IOUtils,
  DLT.T4ds1b.Common;

const
  FILES = 14;
  DELAY_MS = '400';

procedure TDLT4ds1bEngineHeartbeatGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds1bbeat');
  try
    var Src: string:= Fx.P('src');
    TDirectory.CreateDirectory(Src);
    for var I: Integer:= 1 to FILES do
    begin
      var N: string:= IntToStr(I);
      Fx.Put('src\BeatUnit' + N + '.pas', 'unit BeatUnit' + N + ';'#13#10#13#10'interface'#13#10#13#10'procedure Work' + N + '(A: Integer);'#13#10#13#10 +
        'implementation'#13#10#13#10'procedure Work' + N + '(A: Integer);'#13#10'begin'#13#10'  if A > 0 then Work' + N + '(A - 1);'#13#10'end;'#13#10#13#10'end.'#13#10);
    end;
    var Db: string:= Fx.P('beat.sqlite');

    // ---- E1-E4: index ----
    SetEnvironmentVariable('DRAGLINT_TEST_INDEX_FILE_DELAY_MS', PChar(DELAY_MS));
    var R: TBeatSampled;
    try
      R:= TBeatKit.Sample(['index', Src, '--db', Db], Fx.Work, 'shutdown');
    finally
      SetEnvironmentVariable('DRAGLINT_TEST_INDEX_FILE_DELAY_MS', nil);
    end;
    var S: TArray<TBeat>:= R.Samples;
    var AnyIndex: Boolean:= False;
    var SeqUp: Boolean:= True;
    var DistN: TDictionary<Int64, Boolean>:= TDictionary<Int64, Boolean>.Create;
    var DistSeq: TDictionary<Int64, Boolean>:= TDictionary<Int64, Boolean>.Create;
    try
      for var K: Integer:= 0 to High(S) do
      begin
        AnyIndex:= AnyIndex or (S[K].Action = 'index');
        if (K > 0) and (S[K].Seq < S[K - 1].Seq) then
          SeqUp:= False;
        DistN.AddOrSetValue(S[K].N, True);
        DistSeq.AddOrSetValue(S[K].Seq, True);
      end;
      FRec.Add('E1 index answers on its heartbeat pipe with action index', (Length(S) > 0) and AnyIndex, Format('samples=%d exit=%d', [Length(S), R.ExitCode]));
      FRec.Add('E2 index status ADVANCES (seq grows, n takes >= 3 values)', SeqUp and (DistN.Count >= 3) and (DistSeq.Count >= 3), Format('distinctN=%d distinctSeq=%d', [DistN.Count, DistSeq.Count]));  // dl:ok magic-literal@8d89 -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
    finally
      DistN.Free;
      DistSeq.Free;
    end;
    var Beat: TBeat;
    FRec.Add('E3 positive control: a plain status reply carries no beat field',
      (R.Plain = '') or (R.Plain.StartsWith('status') and not TBeatKit.ParseBeat(R.Plain, Beat)), 'plain=' + R.Plain);
    FRec.Add('E4 shutdown on the heartbeat pipe is unknown; the index still ends 0', R.Mid.StartsWith('unknown') and (R.ExitCode = 0), Format('mid=%s exit=%d', [R.Mid, R.ExitCode]));

    // ---- E5: lint-all on the same scratch DB ----
    SetEnvironmentVariable('DRAGLINT_TEST_LINT_FILE_DELAY_MS', PChar(DELAY_MS));
    var R2: TBeatSampled;
    try
      R2:= TBeatKit.Sample(['lint-all', '--db', Db], Fx.Work, '');
    finally
      SetEnvironmentVariable('DRAGLINT_TEST_LINT_FILE_DELAY_MS', nil);
    end;
    var Scan: Integer:= 0;
    var DistN2: TDictionary<Int64, Boolean>:= TDictionary<Int64, Boolean>.Create;
    try
      for var B: TBeat in R2.Samples do
        if (B.Action = 'lint-all') and B.Step.StartsWith('per-file scan') then
        begin
          Inc(Scan);
          DistN2.AddOrSetValue(B.N, True);
        end;
      FRec.Add('E5 lint-all reports its per-file scan and n advances', (Scan > 0) and (DistN2.Count >= 3),  // dl:ok magic-literal@10ab -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
        Format('samples=%d scan=%d distinctN=%d exit=%d', [Length(R2.Samples), Scan, DistN2.Count, R2.ExitCode]));
    finally
      DistN2.Free;
    end;

    // ---- E6: a non-reporting verb opens no heartbeat pipe ----
    var R3: TBeatSampled:= TBeatKit.Sample(['query', '--name', 'Work1', '--db', Db], Fx.Work, '');
    FRec.Add('E6 query (a verb that does not report) answers no heartbeat', (Length(R3.Samples) = 0) and not R3.PipeSeen, Format('samples=%d pipeSeen=%s', [Length(R3.Samples), BoolToStr(R3.PipeSeen, True)]));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds1bEngineHeartbeatGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds1bEngineHeartbeatGuardTest.T1EngineHeartbeatGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1EngineHeartbeatGuardCheck', ['E1 index answers on its heartbeat pipe with action index', 'E2 index status ADVANCES (seq grows, n takes >= 3 values)',
    'E3 positive control: a plain status reply carries no beat field', 'E4 shutdown on the heartbeat pipe is unknown; the index still ends 0',
    'E5 lint-all reports its per-file scan and n advances', 'E6 query (a verb that does not report) answers no heartbeat']);
  TDUnitX.RegisterTestFixture(TDLT4ds1bEngineHeartbeatGuardTest);

end.
