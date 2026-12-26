unit DLT.V240idxevid24.Evidence;

/// <summary>fixed-array-counter-unchecked (2.4, OFF by default since 2.8): a step counter (E1) or a copy of a count
/// (E2) indexing a FIXED-SIZE array with no capacity test on any path is reported at the access. The five
/// real overruns of the 2.4 sample fire (uIdxEvidReal.pas); three more positive controls fire; eleven
/// guarded / out-of-scope shapes stay silent (uIdxEvidControls.pas). From 2.4 index-possibly-out-of-range is
/// OFF by default and, when enabled, does not report an access the evidence rule already reported.</summary>
/// <remarks>RED on 2.3: the rule id does not exist (0 findings, rules --json has no row) and the sweep is ON.
/// Category v240idxevid24. Fixtures tests\fixtures\v240\idxevid24\.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Behaviour of the evidence rule and the new default state of the sweep.</summary>
  [TestFixture]
  [Category('v240idxevid24')]
  TDLV240IdxEvidTest = class
  public
    /// <summary>Each of the five real bugs is reported once, at its access line.</summary>
    /// <param name="pMarker">Marker of the access line.</param>
    [Test]
    [TestCase('TP1 port append', 'HIT TP1')]
    [TestCase('TP2 timer-loop append', 'HIT TP2')]
    [TestCase('TP3 summed counter', 'HIT TP3')]
    [TestCase('TP4 write after step', 'HIT TP4')]
    [TestCase('TP5 count copy into 1-based array', 'HIT TP5')]
    procedure RealBugFires(const pMarker: string);
    /// <summary>The real-bug unit yields exactly five findings (no for counter, no guarded append).</summary>
    [Test] procedure RealBugsOnlyFive;
    /// <summary>Positive controls H1..H3 fire once each.</summary>
    /// <param name="pMarker">Marker of the access line.</param>
    [Test]
    [TestCase('H1 dataset walk', 'HIT H1')]
    [TestCase('H2 step then write', 'HIT H2')]
    [TestCase('H3 for over another collection', 'HIT H3')]
    procedure ControlFires(const pMarker: string);
    /// <summary>The controls unit yields only the three H findings: S1..S11 are silent.</summary>
    [Test] procedure GuardedShapesSilent;
    /// <summary>A default lint (no --rule) runs neither the evidence rule nor the sweep.</summary>
    [Test] procedure DefaultRunsNeither;
    /// <summary>rules --json: both rules are OFF by default.</summary>
    [Test] procedure RuleDefaults;
    /// <summary>Both on: the sweep does not double-report the five accesses.</summary>
    [Test] procedure SweepDefersToEvidence;
    /// <summary>Sweep alone (evidence rule not run): it still reports the five accesses itself.</summary>
    [Test] procedure SweepAloneKeepsTheFive;
    /// <summary>The sweep keeps its recall on a shape the evidence rule leaves (S4 compared index).</summary>
    [Test] procedure SweepKeepsComparedIndex;
    /// <summary>The message names the array with its declared bounds, the step line and the fix.</summary>
    [Test] procedure MessageNamesBoundsAndFix;
  end;

implementation

{ t4ds4 own-runner map: this unit asserts the rule fires on its TP lines }
// positive-control: fixed-array-counter-unchecked

uses
  System.SysUtils,
  DLT.WorkDir,
  DLT.Engine,
  DLT.Process,
  DLT.V240idxevid24.Kit;

const
  REAL_UNIT = 'uIdxEvidReal.pas';
  CTRL_UNIT = 'uIdxEvidControls.pas';
  REAL_COUNT = 5;
  CTRL_HITS = 3;
  RULE_ROW_CHARS = 400;

procedure TDLV240IdxEvidTest.RealBugFires(const pMarker: string);
begin
  var LAll: TArray<TIdxFind>:= TIdxEvidKit.Lint(REAL_UNIT, ['--rule', RULE_EVID]);
  Assert.AreEqual(1, TIdxEvidKit.CountAt(REAL_UNIT, pMarker, RULE_EVID, LAll), pMarker + ' reported once');
end;

procedure TDLV240IdxEvidTest.RealBugsOnlyFive;
begin
  var LAll: TArray<TIdxFind>:= TIdxEvidKit.Lint(REAL_UNIT, ['--rule', RULE_EVID]);
  Assert.AreEqual(REAL_COUNT, TIdxEvidKit.CountRule(RULE_EVID, LAll), 'exactly the five marked accesses');
end;

procedure TDLV240IdxEvidTest.ControlFires(const pMarker: string);
begin
  var LAll: TArray<TIdxFind>:= TIdxEvidKit.Lint(CTRL_UNIT, ['--rule', RULE_EVID]);
  Assert.AreEqual(1, TIdxEvidKit.CountAt(CTRL_UNIT, pMarker, RULE_EVID, LAll), pMarker + ' reported once');
end;

// positive-control: fixed-array-counter-unchecked (H1..H3 in the same unit must fire, see ControlFires)
procedure TDLV240IdxEvidTest.GuardedShapesSilent;
begin
  var LAll: TArray<TIdxFind>:= TIdxEvidKit.Lint(CTRL_UNIT, ['--rule', RULE_EVID]);
  Assert.AreEqual(CTRL_HITS, TIdxEvidKit.CountRule(RULE_EVID, LAll), 'only H1..H3; S1..S11 silent');
end;

procedure TDLV240IdxEvidTest.DefaultRunsNeither;
begin
  var LAll: TArray<TIdxFind>;
  TDLProcess.PlainDefaults:= True;  { the subject is a run without --enable }
  try
    LAll:= TIdxEvidKit.Lint(REAL_UNIT, []);
  finally
    TDLProcess.PlainDefaults:= False;
  end;
  Assert.AreEqual(0, TIdxEvidKit.CountRule(RULE_EVID, LAll), 'evidence rule OFF by default since 2.8 (11 of 20 findings right)');
  Assert.AreEqual(0, TIdxEvidKit.CountRule(RULE_SWEEP, LAll), 'sweep OFF by default');
end;

{ True when the rules --json row of pId says default_enabled = pOn. }
function DefaultIs(const pJson, pId: string; pOn: Boolean): Boolean;
begin
  var LAt: Integer:= pJson.IndexOf('"' + pId + '"');
  Assert.IsTrue(LAt >= 0, 'rules --json lists ' + pId);
  var LTail: string:= pJson.Substring(LAt, RULE_ROW_CHARS);
  Result:= LTail.Contains('"default_enabled":' + (if pOn then 'true' else 'false'));
end;

procedure TDLV240IdxEvidTest.RuleDefaults;
begin
  var LDir: string:= TDLWorkDir.New('v240idxevid24');
  try
    var LRun: TDLRunResult:= TDLEngine.Run(['rules', '--json'], LDir);
    Assert.IsTrue(DefaultIs(LRun.StdOut, RULE_EVID, False), RULE_EVID + ' OFF by default since 2.8');
    Assert.IsTrue(DefaultIs(LRun.StdOut, RULE_SWEEP, False), RULE_SWEEP + ' OFF by default');
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

procedure TDLV240IdxEvidTest.SweepDefersToEvidence;
begin
  var LAll: TArray<TIdxFind>:= TIdxEvidKit.Lint(REAL_UNIT, ['--enable', RULE_SWEEP + ',' + RULE_EVID]);
  Assert.AreEqual(REAL_COUNT, TIdxEvidKit.CountRule(RULE_EVID, LAll), 'evidence rule reports the five');
  Assert.AreEqual(0, TIdxEvidKit.CountRule(RULE_SWEEP, LAll), 'the sweep does not report them again');
end;

// positive-control: index-possibly-out-of-range (green on 2.3: 5 findings; deferring must depend on the evidence rule being ON)
procedure TDLV240IdxEvidTest.SweepAloneKeepsTheFive;
begin
  var LAll: TArray<TIdxFind>:= TIdxEvidKit.Lint(REAL_UNIT, ['--rule', RULE_SWEEP]);
  Assert.AreEqual(REAL_COUNT, TIdxEvidKit.CountRule(RULE_SWEEP, LAll), 'the sweep alone keeps the five');
end;

// positive-control: index-possibly-out-of-range (green on 2.3 already; must stay green)
procedure TDLV240IdxEvidTest.SweepKeepsComparedIndex;
begin
  var LAll: TArray<TIdxFind>:= TIdxEvidKit.Lint(CTRL_UNIT, ['--rule', RULE_SWEEP]);
  Assert.IsTrue(TIdxEvidKit.CountRule(RULE_SWEEP, LAll) >= 1, 'the sweep still reports in the controls unit');
  Assert.AreEqual(0, TIdxEvidKit.CountRule(RULE_EVID, LAll), '--rule runs one rule only');
end;

procedure TDLV240IdxEvidTest.MessageNamesBoundsAndFix;
begin
  var LAll: TArray<TIdxFind>:= TIdxEvidKit.Lint(REAL_UNIT, ['--rule', RULE_EVID]);
  var LMsg: string:= TIdxEvidKit.MsgAt(REAL_UNIT, 'HIT TP1', RULE_EVID, LAll);
  Assert.IsTrue(LMsg.Contains('fixed-size array FChannels[0 .. 100]'), 'declared bounds in the message: ' + LMsg);
  Assert.IsTrue(LMsg.Contains('High(FChannels)'), 'the fix names the capacity test: ' + LMsg);
  Assert.IsTrue(LMsg.Contains('stepped at line'), 'the step line is named: ' + LMsg);
  var LCopyMsg: string:= TIdxEvidKit.MsgAt(REAL_UNIT, 'HIT TP5', RULE_EVID, LAll);
  Assert.IsTrue(LCopyMsg.Contains('copies the count FSampleCount'), 'E2 names the count: ' + LCopyMsg);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240IdxEvidTest);

end.
