unit DLT.V171dccgate.Gate;

/// <summary>Lane DCCGATE (1.71): the DLTester compiler gate TT4eDcc is sized by DLTESTER_DCC_SLOTS or by the machine, its
/// waits are announced and bounded by DLTESTER_DCC_MAX_WAIT_S, and engine runs that cannot start a compiler do not take it.</summary>
/// <remarks>S1 SlotsFrom: an env value 1..64 wins, else Max(3, Min(cores div 4, RAM GB div 4)). S2 WaitMsFrom: env seconds
/// 1..86400, else T4E_GATE_WAIT_MS. S3 Slot honours MaxSlots: MaxSlots slots of a PRIVATE semaphore are handed out, the next
/// one raises naming the slot stage. W1 a wait writes a note ("waiting for a dcc slot ... since") and the failure names the
/// two variables. W2 CONTROL a free slot writes no note. G1 the gated engine runs that never compile (a negative "nothing to
/// compile" run, a usage error, --no-compile-gate) run on the plain process route. R1 a count that is below the cap once
/// grants the slot (the INT2 1.70 race: the loop saw 2, the re-count saw 3 and raised "after the 1800000 ms budget" 26-71 s
/// in). R2 a saturated count fails within the budget plus one short poll. R3 dcc runs of the gate's own holders are not foreign
/// load (3 slots, 2 holders compiling + 1 foreign dcc -> the 3rd slot is granted). Gate settings restored in TearDown.
/// Category v171dccgate.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Configurable, visible, bounded dcc gate.</summary>
  [TestFixture]
  [Category('v171dccgate')]
  TDLV171DccGateTest = class
  strict private
    FNotes: TArray<string>;
  public
    /// <summary>Private semaphore, short budget, note capture.</summary>
    [Setup] procedure Setup;
    /// <summary>Restores the gate configuration.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Slot count from the environment or the machine.</summary>
    [Test] procedure S1_SlotsFromEnvOrMachine;
    /// <summary>Gate budget from the environment.</summary>
    [Test] procedure S2_WaitMsFromEnv;
    /// <summary>Slot hands out exactly MaxSlots slots.</summary>
    [Test] procedure S3_SlotHonoursMaxSlots;
    /// <summary>A wait is announced and its failure names the knobs.</summary>
    [Test] procedure W1_WaitIsAnnouncedAndNamed;
    /// <summary>A free slot announces nothing (control).</summary>
    [Test] procedure W2_FreeSlotWritesNoNote;
    /// <summary>Engine runs that never compile do not take the gate.</summary>
    [Test] procedure G1_NonCompilingRunsAreUngated;
    /// <summary>A count that drops below the cap once lets the slot through (INT2 1.70: 122 rows raised "after the budget" 26-71 s in).</summary>
    [Test] procedure R1_CountDropPassesEvenIfItRisesAgain;
    /// <summary>A saturated machine fails after the budget, not after a whole poll interval past it.</summary>
    [Test] procedure R2_SaturatedFailsAtTheBudget;
    /// <summary>The gate's own slot holders are not counted as foreign load.</summary>
    [Test] procedure R3_OwnHoldersAreNotForeignLoad;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.T4e.Dcc;  // dl:ok uses-global-census@7525 -- REVIEWED 2026-12-18 DCCGATE: the test reads the gate's own env-name and default constants to pin them; they are its contract, not a travels-together pair

const
  TEST_BUDGET_MS = 600;
  RAISE_CEILING_MS = 20000;
  BIG_CORES = 32;
  BIG_RAM_GB = 95;
  BIG_DEFAULT = 8;
  SMALL_CORES = 4;
  SMALL_RAM_GB = 8;
  ENV_SLOTS = 5;
  ENV_WAIT_S = 120;
  MS_PER_S = 1000;
  DEFAULT_BUDGET_MS = 600_000;
  ON_TIME = 0.9; { a wait may end a little before the budget (timer granularity) }
  HEADROOM = 2; { slots above the machine's dcc count, so the count stage never decides S3 / W1 }

procedure TDLV171DccGateTest.Setup;
begin
  FNotes:= nil;
  TT4eDcc.SemaphoreName:= 'Local\DLTester.V171.' + TGUID.NewGuid.ToString.Replace('{', '').Replace('}', '').Replace('-', '');
  TT4eDcc.GateWaitMs:= TEST_BUDGET_MS;
  TT4eDcc.OnWaitNote:=
    procedure(pLine: string)
    begin
      FNotes:= FNotes + [pLine];
    end;
end;

procedure TDLV171DccGateTest.TearDown;
begin
  TT4eDcc.SemaphoreName:= '';
  TT4eDcc.OnWaitNote:= nil;
  TT4eDcc.ResetConfig;
end;

procedure TDLV171DccGateTest.S1_SlotsFromEnvOrMachine;
begin
  Assert.AreEqual(ENV_SLOTS, TT4eDcc.SlotsFrom(IntToStr(ENV_SLOTS), BIG_CORES, BIG_RAM_GB), 'a valid env value wins');
  Assert.AreEqual(BIG_DEFAULT, TT4eDcc.SlotsFrom('', BIG_CORES, BIG_RAM_GB), 'unset: 32 cores / 95 GB -> 8');
  Assert.AreEqual(BIG_DEFAULT, TT4eDcc.SlotsFrom('x', BIG_CORES, BIG_RAM_GB), 'not a number -> the default');
  Assert.AreEqual(BIG_DEFAULT, TT4eDcc.SlotsFrom('0', BIG_CORES, BIG_RAM_GB), '0 is out of range -> the default');
  Assert.AreEqual(BIG_DEFAULT, TT4eDcc.SlotsFrom('65', BIG_CORES, BIG_RAM_GB), '65 is out of range -> the default');
  Assert.AreEqual(T4E_MAX_DCC, TT4eDcc.SlotsFrom('', SMALL_CORES, SMALL_RAM_GB), 'a small machine keeps the floor of 3');
end;

procedure TDLV171DccGateTest.S2_WaitMsFromEnv;
begin
  Assert.AreEqual(Cardinal(ENV_WAIT_S * MS_PER_S), TT4eDcc.WaitMsFrom(IntToStr(ENV_WAIT_S)), 'env seconds -> ms');
  Assert.AreEqual(Cardinal(T4E_GATE_WAIT_MS), TT4eDcc.WaitMsFrom(''), 'unset -> the default');
  Assert.AreEqual(Cardinal(T4E_GATE_WAIT_MS), TT4eDcc.WaitMsFrom('-3'), 'negative -> the default');
  Assert.AreEqual(Cardinal(DEFAULT_BUDGET_MS), T4E_GATE_WAIT_MS, 'the default budget is 10 min (TWINTIMEOUT 1.71)');
end;

procedure TDLV171DccGateTest.S3_SlotHonoursMaxSlots;
begin
  var M: Integer:= TT4eDcc.MachineDccCount + HEADROOM;
  TT4eDcc.MaxSlots:= M;
  var Held: TArray<IT4eSlot>:= nil;
  for var I: Integer:= 1 to M do
    Held:= Held + [TT4eDcc.Slot(False)];
  var Msg: string:= '';
  try
    Held:= Held + [TT4eDcc.Slot(False)];
  except
    on E: ET4eDcc do
      Msg:= E.Message;
  end;
  Assert.AreEqual(M, Integer(Length(Held)), 'exactly MaxSlots slots are handed out');
  Assert.IsTrue(Msg.Contains('a dcc slot'), 'slot ' + IntToStr(M + 1) + ' raises at the slot stage; got [' + Msg + ']');
end;

procedure TDLV171DccGateTest.W1_WaitIsAnnouncedAndNamed;
begin
  var M: Integer:= TT4eDcc.MachineDccCount + HEADROOM;
  TT4eDcc.MaxSlots:= M;
  var Held: TArray<IT4eSlot>:= nil;
  for var I: Integer:= 1 to M do
    Held:= Held + [TT4eDcc.Slot(False)];
  Assert.AreEqual(0, Integer(Length(FNotes)), 'free slots are taken without a note');
  var Msg: string:= '';
  var Started: TDateTime:= Now;
  try
    TT4eDcc.Slot(False);
  except
    on E: ET4eDcc do
      Msg:= E.Message;
  end;
  Assert.IsTrue((Now - Started) * SecsPerDay * MS_PER_S < RAISE_CEILING_MS, 'bounded by the lowered budget');
  Assert.IsTrue(Length(FNotes) >= 1, 'the wait is announced');
  Assert.IsTrue(FNotes[0].Contains('waiting for a dcc slot') and FNotes[0].Contains('since'),
    'the note names the stage and its start; got [' + FNotes[0] + ']');
  Assert.IsTrue(FNotes[0].Contains('/' + IntToStr(M)), 'the note shows the cap; got [' + FNotes[0] + ']');
  Assert.IsTrue(Msg.Contains(T4E_DCC_SLOTS_ENV) and Msg.Contains(T4E_DCC_MAX_WAIT_ENV),
    'the failure names both knobs; got [' + Msg + ']');
end;

procedure TDLV171DccGateTest.W2_FreeSlotWritesNoNote;
begin
  TT4eDcc.MaxSlots:= TT4eDcc.MachineDccCount + HEADROOM;
  var S: IT4eSlot:= TT4eDcc.Slot(False);
  Assert.IsNotNull(S, 'a free gate hands out a slot');
  Assert.AreEqual(0, Integer(Length(FNotes)), 'and says nothing');
end;

procedure TDLV171DccGateTest.G1_NonCompilingRunsAreUngated;
const
  { unit (repo-relative) | text that proves the non-compiling run is on the plain process route }
  ROWS: array[0..2, 0..1] of string = (
    ('tests\dltester\areas\t4e7\DLT.T4e7.LintTreeCompileShadow.pas',
     'R2:= TJSONObject.ParseJSONValue(TDLProcess.Run(TDLPaths.EngineExe, A, Fx.Work'),
    ('tests\dltester\areas\t4e7\DLT.T4e7.LintfixCompilegate.pas',
     '[''--project'', Cc.Proj, ''--no-compile-gate''], Fx.Work, False)'),
    ('tests\dltester\areas\t4e7\DLT.T4e7.LintfixCompilegate.pas',
     'Fix(E, GOOD_LINE, [''--compile-gate''], Fx.Work, False)'));
begin
  for var I: Integer:= Low(ROWS) to High(ROWS) do
  begin
    var Src: string:= TFile.ReadAllText(TDLPaths.Repo(ROWS[I, 0]));
    Assert.IsTrue(Src.Contains(ROWS[I, 1]), ROWS[I, 0] + ': the run that never compiles still takes the gate; want [' +
      ROWS[I, 1] + ']');
  end;
end;

procedure TDLV171DccGateTest.R1_CountDropPassesEvenIfItRisesAgain;
begin
  TT4eDcc.MaxSlots:= T4E_MAX_DCC;
  var Calls: Integer:= 0;
  TT4eDcc.DccCounter:=
    function: Integer
    begin
      Inc(Calls);
      Result:= (if Calls = 1 then T4E_MAX_DCC - 1 else T4E_MAX_DCC);
    end;
  var Msg: string:= '';
  var S: IT4eSlot:= nil;
  try
    S:= TT4eDcc.Slot(False);
  except
    on E: ET4eDcc do
      Msg:= E.Message;
  end;
  Assert.IsNotNull(S, 'the count was below the cap when asked: the slot is granted; got [' + Msg + ']');
end;

procedure TDLV171DccGateTest.R2_SaturatedFailsAtTheBudget;
const
  OVER = 5;
  LATE_MS = 2500; { the old gate slept a whole 3 s poll past a 600 ms budget }
begin
  TT4eDcc.MaxSlots:= T4E_MAX_DCC;
  TT4eDcc.DccCounter:=
    function: Integer
    begin
      Result:= T4E_MAX_DCC + OVER;
    end;
  var Msg: string:= '';
  var Started: TDateTime:= Now;
  try
    TT4eDcc.Slot(False);
  except
    on E: ET4eDcc do
      Msg:= E.Message;
  end;
  var Ms: Double:= (Now - Started) * SecsPerDay * MS_PER_S;
  Assert.IsTrue(Msg.Contains('dcc processes'), 'a saturated machine fails at the count stage; got [' + Msg + ']');
  Assert.IsTrue(Ms >= TEST_BUDGET_MS * ON_TIME, 'it waited the budget: ' + IntToStr(Round(Ms)) + ' ms');
  Assert.IsTrue(Ms < LATE_MS, 'and not a poll interval past it: ' + IntToStr(Round(Ms)) + ' ms');
end;

procedure TDLV171DccGateTest.R3_OwnHoldersAreNotForeignLoad;
begin
  TT4eDcc.MaxSlots:= T4E_MAX_DCC;
  var Held: TArray<IT4eSlot>:= nil;
  TT4eDcc.DccCounter:=
    function: Integer
    begin
      Result:= Length(Held) + 1; { every holder runs one dcc, one foreign build runs beside them }
    end;
  for var I: Integer:= 1 to T4E_MAX_DCC do
    Held:= Held + [TT4eDcc.Slot(False)];
  Assert.AreEqual(T4E_MAX_DCC, Integer(Length(Held)), 'all slots granted while only the holders compile');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171DccGateTest);

end.
