unit DLT.V169Int.ShutdownSeen;

/// <summary>v169 INT-ROLL4: GShutdownSeen of src\lsp\DRagLint.LSP.Proxy.pas was a plain Boolean written by the C>S pump
/// thread and read and reset by the main thread with no lock (RC-H-2 finding, rule thread-writes-global-unlocked). It is
/// now an Integer touched only through TInterlocked. T1 lints a scratch copy of the REAL unit with the rule on and demands
/// no finding for it; T2 is the positive control (the same copy with the plain write put back MUST report, so T1 cannot
/// pass with the rule off); T3 hammers the Exchange / CompareExchange protocol from two threads.</summary>
/// <remarks>T1/T2 are SPAWNED engine runs (DLT.T3s1.Common). Category v169int.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>INT-ROLL4 GShutdownSeen checks.</summary>
  [TestFixture]
  [Category('v169int')]
  TDLV169IntShutdownSeenTest = class
  public
    /// <summary>The real proxy unit has no unlocked thread write of GShutdownSeen.</summary>
    [Test] procedure T1ProxyUnitIsClean;
    /// <summary>Positive control: re-introducing the plain write makes the rule report it.</summary>
    [Test] procedure T2PlainWriteIsReported;
    /// <summary>Two threads: every set by the writer is seen exactly once by the resetting reader.</summary>
    [Test] procedure T3TwoThreadStress;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.IOUtils,
  DLT.Paths,
  DLT.TwinKit,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4bs6.Rcg;

const
  PROXY_REL = 'src\lsp\DRagLint.LSP.Proxy.pas';
  PLAIN_SET = 'TInterlocked.Exchange(GShutdownSeen, 1);';
  CFG_ON = '{ "enabled": ["thread-writes-global-unlocked"] }';
  RULE_THREAD = 'thread-writes-global-unlocked';
  STRESS_ROUNDS = 20000;

/// Lines of the rule's findings in a scratch copy of the proxy unit whose text was passed through pPatch.
function ThreadFindsOf(const pTag: string; const pPlainWrite: Boolean): TArray<Integer>;
begin
  var Fx: TC4Fx:= TC4Fx.Create(pTag);
  try
    var Src: string:= Fx.P('src');
    TDirectory.CreateDirectory(Src);
    var Dst: string:= TPath.Combine(Src, 'DRagLint.LSP.Proxy.pas');
    var Txt: string:= TFile.ReadAllText(TDLPaths.Repo(PROXY_REL));
    if pPlainWrite then Txt:= Txt.Replace(PLAIN_SET, 'GShutdownSeen:= 1;');
    TFile.WriteAllText(Dst, Txt);
    var Db: string:= TT4fDb.Guard(Fx.P('proxy.sqlite'));
    var Idx: TDLProcResult:= TT3.Go(Fx, ['index', Src, '--db', Db]);
    Assert.AreEqual(0, Integer(Idx.ExitCode), 'index of the scratch proxy unit');
    var Cfg: string:= TT6Rcg.Cfg(Fx, 'on.json', CFG_ON);
    var All: TArray<string>:= nil;
    for var F: TTwinFind in TT3.Finds(Fx, ['lint', Dst, '--db', Db, '--config', Cfg]) do
      All:= All + [F.Rule + ':' + IntToStr(F.Line)];
    Result:= TT6Rcg.LinesOf(All, RULE_THREAD);
  finally
    Fx.Free;
  end;
end;

procedure TDLV169IntShutdownSeenTest.T1ProxyUnitIsClean;
begin
  var Got: TArray<Integer>:= ThreadFindsOf('v169int1', False);
  Assert.IsTrue(Length(Got) = 0, 'thread-writes-global-unlocked on the proxy unit: ' + TT6Rcg.Show(Got));
end;

// positive-control: thread-writes-global-unlocked
procedure TDLV169IntShutdownSeenTest.T2PlainWriteIsReported;
begin
  var Got: TArray<Integer>:= ThreadFindsOf('v169int2', True);
  Assert.IsTrue(Length(Got) > 0, 'a plain GShutdownSeen write from the pump thread must be reported');
end;

type
  /// Writer thread of T3: sets the flag once per round, waits for the reader to reset it.
  TStressWriter = class(TThread)
  strict private
    FFlag: PInteger;
    FAck: TEvent;
    FSets: Integer;
  protected
    procedure Execute; override;
  public
    constructor Create(pFlag: PInteger; pAck: TEvent);
    property Sets: Integer read FSets;
  end;

constructor TStressWriter.Create(pFlag: PInteger; pAck: TEvent);
begin
  inherited Create(False);
  FFlag:= pFlag;
  FAck:= pAck;
end;

procedure TStressWriter.Execute;
begin
  try
    for var I: Integer:= 1 to STRESS_ROUNDS do
    begin
      TInterlocked.Exchange(FFlag^, 1);
      Inc(FSets);
      FAck.WaitFor(INFINITE);
      FAck.ResetEvent;
    end;
  except  // dl:ok try-except-swallowed@84dd -- REVIEWED 2026-12-15 v169 INT-ROLL6: the handler reports through the flag and the short FSets count, which the test asserts
    { a failed round leaves FSets short; the test's Sets assertion reports it }
    on E: Exception do TInterlocked.Exchange(FFlag^, -1);
  end;
end;

procedure TDLV169IntShutdownSeenTest.T3TwoThreadStress;
begin
  var Flag: Integer:= 0;
  var Seen: Integer:= 0;
  var Ack: TEvent:= TEvent.Create(nil, True, False, '');
  try
    var W: TStressWriter:= TStressWriter.Create(@Flag, Ack);
    try
      for var I: Integer:= 1 to STRESS_ROUNDS do
      begin
        while TInterlocked.CompareExchange(Flag, 0, 0) = 0 do TThread.Yield;
        TInterlocked.Exchange(Flag, 0);
        Inc(Seen);
        Ack.SetEvent;
      end;
      W.WaitFor;
      Assert.AreEqual(STRESS_ROUNDS, W.Sets, 'writer rounds');
    finally
      W.Free;
    end;
    Assert.AreEqual(STRESS_ROUNDS, Seen, 'every set seen once');
    Assert.AreEqual(0, TInterlocked.CompareExchange(Flag, 0, 0), 'flag reset at the end');
  finally
    Ack.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169IntShutdownSeenTest);

end.
