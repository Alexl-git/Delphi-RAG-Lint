unit DLT.T1682.BoundedWaits;

/// <summary>Guard (1.68.2 TESTS item 1, docs\INBOX-t4e10-hang.md): the waits a fixture can sit in are bounded and fail with a NAME -- the dcc gate (mutex + semaphore + machine count share ONE budget) and a hung child (the process route kills the whole job).</summary>
/// <remarks>The 1.68.1 hang sat at 0 CPU with no child alive, before compile-run.bat: that is TT4eDcc.Slot (three consecutive 30 min waits, the last one silent). Tests: B1 Slot number MaxSlots+1 on a PRIVATE MaxSlots semaphore raises ET4eDcc naming the slot stage within the lowered budget, B2 CONTROL a Slot with a free slot returns at once (B1 is not just "Slot always raises"), B3 a hung child is killed at its timeout: TimedOut, exit -1, far under the child's own run time. The gate state is restored in TearDown. Category t1682.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Bounded waits of the t4e10 / dcc-gate fixtures.</summary>
  [TestFixture]
  [Category('t1682')]
  TDLT1682BoundedWaitsTest = class
  public
    /// <summary>Gives the gate a private semaphore and a short budget.</summary>
    [Setup] procedure Setup;
    /// <summary>Restores the machine-wide gate settings.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A full gate raises a named ET4eDcc within the budget.</summary>
    [Test] procedure B1_FullGateRaisesNamed;
    /// <summary>A free gate returns a slot (positive control).</summary>
    [Test] procedure B2_FreeGateReturnsSlot;
    /// <summary>A hung child is killed at the process timeout.</summary>
    [Test] procedure B3_HungChildIsKilledAtTimeout;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  DLT.Process,
  DLT.T4e.Dcc;

const
  TEST_BUDGET_MS = 600;
  RAISE_CEILING_MS = 20000;
  CHILD_TIMEOUT_MS = 700;
  CHILD_PING_COUNT = 40;

procedure TDLT1682BoundedWaitsTest.Setup;
begin
  TT4eDcc.SemaphoreName:= 'Local\DLTester.T1682.' + TGUID.NewGuid.ToString.Replace('{', '').Replace('}', '').Replace('-', '');
  TT4eDcc.GateWaitMs:= TEST_BUDGET_MS;
end;

procedure TDLT1682BoundedWaitsTest.TearDown;
begin
  TT4eDcc.SemaphoreName:= '';
  TT4eDcc.ResetConfig;
end;

procedure TDLT1682BoundedWaitsTest.B1_FullGateRaisesNamed;
begin
  if TT4eDcc.MachineDccCount >= TT4eDcc.MaxSlots then
  begin
    Assert.Pass('SKIP: the machine already runs ' + IntToStr(TT4eDcc.MaxSlots) + ' dcc processes: the stage after the semaphore is not reachable now');
    Exit;
  end;
  var Held: TArray<IT4eSlot>:= nil;
  for var I: Integer:= 1 to TT4eDcc.MaxSlots do
    Held:= Held + [TT4eDcc.Slot(False)];
  var Sw: TStopwatch:= TStopwatch.StartNew;
  var Msg: string:= '';
  try
    TT4eDcc.Slot(False);
  except
    on E: ET4eDcc do
      Msg:= E.Message;
  end;
  Assert.IsTrue(Msg.Contains('a dcc slot'), 'the failure names the stage; got [' + Msg + ']');
  Assert.IsTrue(Sw.ElapsedMilliseconds < RAISE_CEILING_MS, 'bounded: took ' + IntToStr(Sw.ElapsedMilliseconds) + ' ms');
  Held[0]:= nil;
end;

procedure TDLT1682BoundedWaitsTest.B2_FreeGateReturnsSlot;
begin
  if TT4eDcc.MachineDccCount >= TT4eDcc.MaxSlots then
  begin
    Assert.Pass('SKIP: the machine already runs ' + IntToStr(TT4eDcc.MaxSlots) + ' dcc processes: a free slot still waits on the count');
    Exit;
  end;
  var S: IT4eSlot:= TT4eDcc.Slot(False);
  Assert.IsNotNull(S, 'a free gate hands out a slot');
end;

procedure TDLT1682BoundedWaitsTest.B3_HungChildIsKilledAtTimeout;
begin
  var R: TDLProcResult:= TDLProcess.Run('cmd.exe', ['/c', 'ping -n ' + IntToStr(CHILD_PING_COUNT) + ' 127.0.0.1 >nul'], '', CHILD_TIMEOUT_MS);
  Assert.IsTrue(R.TimedOut, 'the hung child is reported TimedOut');
  Assert.AreEqual(-1, R.ExitCode, 'exit -1 on timeout');
  Assert.IsTrue(R.ElapsedMs < RAISE_CEILING_MS, 'killed at the timeout, not at the child run time: ' + IntToStr(R.ElapsedMs) + ' ms');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT1682BoundedWaitsTest);

end.
