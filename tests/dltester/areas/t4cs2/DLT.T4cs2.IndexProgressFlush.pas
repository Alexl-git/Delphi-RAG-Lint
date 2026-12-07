unit DLT.T4cs2.IndexProgressFlush;

/// <summary>Twin of run_index_progress_flush.ps1 (Task 4e): the index progress lines are flushed as they are written, so a log read from OUTSIDE is always complete even when the process dies without running _Halt0. An in-flight `index` over 900 tiny units is sampled repeatedly, then killed with no clean exit (TerminateProcess shape); every in-flight sample and the final post-kill content must end on a line terminator, and no emitted line may exceed the 128-byte TTextBuf (the precondition: a longer line reaches disk in pieces whatever the flush does). Non-vacuity is asserted: the run was still alive when killed, the log grew past the first buffer, at least 4 samples were taken and at least one sample length is not a bare multiple of 128.</summary>
/// <remarks>7 runner checks -> 7 tests, 1:1 (ids = the runner's Check names). The runner pre-flights its work dir against an 84-byte path budget (128 minus 44 bytes of fixed progress-line text) and exits 2 when it is too long; the twin maps its scratch folder to a free drive letter for the child (DLT.T4cs2.Common T4MapDrive, removed in a finally), so the progress lines are short whatever the scratch root length is, and lets the runner's own measured precondition check decide (every emitted line must fit the 128-byte buffer), so a scratch root that is too long fails that check instead of passing. The child runs on a background handle (DLT.T4cs2.Common TT4Proc, killed through its Job Object) with stdout and stderr in files read while it still writes. Category t4cs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_progress_flush.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs2')]
  TDLT4cs2IndexProgressFlushTest = class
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
    procedure T1ProgressFlushCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T3s1.Common,
  DLT.T4cs2.Common;

const
  ID_ALIVE = 'non-vacuity: the run was still ALIVE when we killed it';
  ID_GREW = 'non-vacuity: log grew past the first 128-byte buffer';
  ID_SAMPLES = 'non-vacuity: at least 4 in-flight samples were taken';
  ID_PRE = 'precondition: every emitted line fits the 128-byte Output buffer';
  ID_EVERY = 'every in-flight sample ends on a complete line (nothing stuck in the buffer)';
  ID_AFTER = 'after TerminateProcess the log still ends on a complete line';
  ID_OFFB = 'at least one in-flight sample is NOT a bare 128-byte buffer multiple';
  ALL_IDS: array[0..6] of string = (ID_ALIVE, ID_GREW, ID_SAMPLES, ID_PRE, ID_EVERY, ID_AFTER, ID_OFFB);
  UNIT_COUNT = 900;
  BUFFER_BYTES = 128;
  GROW_BYTES = 4096;
  GROW_LIMIT_MS = 60000;
  GROW_STEP_MS = 40;
  SAMPLE_COUNT = 8;
  SAMPLE_STEP_MS = 120;
  MIN_SAMPLES = 4;
  LF = 10;

function EndsOnLine(const pBytes: TBytes): Boolean;
begin
  Result:= (Length(pBytes) > 0) and (pBytes[High(pBytes)] = LF);
end;

function MaxLineBytes(const pBytes: TBytes): Integer;
begin
  Result:= 0;
  var Run: Integer:= 0;
  for var B: Byte in pBytes do
  begin
    Inc(Run);
    if B = LF then
    begin
      if Run > Result then
        Result:= Run;
      Run:= 0;
    end;
  end;
end;

procedure TDLT4cs2IndexProgressFlushTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('pf');
  try
    var SrcDir: string;
    for var I: Integer:= 0 to UNIT_COUNT - 1 do
    begin
      var N: string:= Format('u%.4d', [I]);
      Fx.Put(N + '.pas', 'unit ' + N + ';'#10'interface'#10'function F' + IntToStr(I) + '(const A: Integer): Integer;'#10'implementation'#10 +
        'function F' + IntToStr(I) + '(const A: Integer): Integer;'#10'begin'#10'  Result := A + ' + IntToStr(I) + ';'#10'end;'#10'end.'#10);
    end;
    var Log: string:= Fx.P('index.log');
    // The scratch root can be long (the HYG runner's is); the child prints full paths, so it sees the folder as a short drive root.
    var Drive: string:= T4MapDrive(Fx.Work);
    var P: TT4Proc:= nil;
    try
      SrcDir:= Drive + '\';
      P:= TT4Proc.Create(TT3.Exe, ['index', SrcDir, '--db', Drive + '\flush.sqlite'], Fx.Work, Log, Fx.P('index.err'), []);
      var Waited: Integer:= 0;
      while (Length(T4ReadShared(Log)) < GROW_BYTES) and not P.HasExited and (Waited < GROW_LIMIT_MS) do
      begin
        Sleep(GROW_STEP_MS);
        Inc(Waited, GROW_STEP_MS);
      end;
      var Samples: TArray<TBytes>:= nil;
      var S: Integer:= 0;
      while (S < SAMPLE_COUNT) and not P.HasExited do
      begin
        Samples:= Samples + [T4ReadShared(Log)];
        Sleep(SAMPLE_STEP_MS);
        Inc(S);
      end;
      var WasAlive: Boolean:= not P.HasExited;
      FRec.Add(ID_ALIVE, WasAlive, 'a run that finished on its own flushes via _Halt0 and proves nothing');
      if WasAlive then
        P.Kill;
      var Final: TBytes:= T4ReadShared(Log);
      FRec.Add(ID_GREW, Length(Final) >= GROW_BYTES, 'bytes=' + IntToStr(Length(Final)));
      FRec.Add(ID_SAMPLES, Length(Samples) >= MIN_SAMPLES, 'samples=' + IntToStr(Length(Samples)));
      var MaxLine: Integer:= MaxLineBytes(Final);
      FRec.Add(ID_PRE, MaxLine <= BUFFER_BYTES, 'longest complete line = ' + IntToStr(MaxLine) + ' bytes (incl CRLF)');
      var Bad: Integer:= 0;
      for var Smp: TBytes in Samples do
        if not EndsOnLine(Smp) then
          Inc(Bad);
      FRec.Add(ID_EVERY, Bad = 0, 'partial samples=' + IntToStr(Bad));
      FRec.Add(ID_AFTER, EndsOnLine(Final), 'final bytes=' + IntToStr(Length(Final)));
      var OffBoundary: Integer:= 0;
      for var Smp: TBytes in Samples do
        if Length(Smp) mod BUFFER_BYTES <> 0 then
          Inc(OffBoundary);
      FRec.Add(ID_OFFB, OffBoundary > 0, IntToStr(OffBoundary) + ' of ' + IntToStr(Length(Samples)) + ' samples off-boundary');
    finally
      P.Free;
      T4UnmapDrive(Drive, Fx.Work);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs2IndexProgressFlushTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs2IndexProgressFlushTest.T1ProgressFlushCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ProgressFlushCheck', ALL_IDS);
  TDUnitX.RegisterTestFixture(TDLT4cs2IndexProgressFlushTest);

end.
