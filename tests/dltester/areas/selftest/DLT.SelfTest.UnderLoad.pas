unit DLT.SelfTest.UnderLoad;

/// <summary>The repeater for time limits must not hide a fault: a red on a free machine counts at once, a lasting red stays red on a full one.</summary>
/// <remarks>DLT.UnderLoad with a given load and planted runs. Category selftest.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Rules of TDLUnderLoad and HoldUntilSeen.</summary>
  [TestFixture]
  [Category('selftest')]
  TDLUnderLoadCases = class
  public
    /// <summary>pReds runs are red before the first green one; pRuns are made, pNotes of them are named, and the verdict is red or not.</summary>
    /// <param name="pLoad">Processor load in percent.</param>
    /// <param name="pReds">Number of red runs before the green one.</param>
    /// <param name="pRuns">Runs expected.</param>
    /// <param name="pNotes">Notes expected.</param>
    /// <param name="pRed">Verdict expected.</param>
    [Test]
    [TestCase('green at once', '99,0,1,0,False')]
    [TestCase('red on a free machine counts', '50,1,1,0,True')]
    [TestCase('just below the line counts', '84.9,1,1,0,True')]
    [TestCase('red on a full machine is measured again', '99,2,3,2,False')]
    [TestCase('a lasting red stays red', '99,99,5,4,True')]
    procedure Measured(const pLoad: Double; pReds, pRuns, pNotes: Integer; pRed: Boolean);
    /// <summary>The hold doubles until enough was seen, and the answer is False when it never is.</summary>
    [Test] procedure HoldDoubles;
    /// <summary>A wait ends with True at the first look that is good, and with False when none is.</summary>
    [Test] procedure WaitUntilLooks;
    /// <summary>The span of a busy thread is above 0 and never above 100.</summary>
    [Test] procedure LoadIsAPercentage;
  end;

implementation

uses
  System.SysUtils,
  Winapi.Windows,
  DLT.UnderLoad;

procedure TDLUnderLoadCases.Measured(const pLoad: Double; pReds, pRuns, pNotes: Integer; pRed: Boolean);
begin
  var Runs: Integer:= 0;
  var Notes: Integer:= 0;
  var Load: Double:= pLoad;
  var Answer: string:= TDLUnderLoad.MeasureAt('planted',
    function: string
    begin
      Inc(Runs);
      Result:= if Runs <= pReds then 'red ' + Runs.ToString else '';
    end,
    function: Double
    begin
      Result:= Load;
    end,
    procedure(pLine: string)
    begin
      Inc(Notes);
      Assert.StartsWith(LOAD_NOTE + 'planted', pLine);
    end);
  Assert.AreEqual(pRuns, Runs, 'runs');
  Assert.AreEqual(pNotes, Notes, 'notes');
  Assert.AreEqual(pRed, Answer <> '', Answer);
end;

procedure TDLUnderLoadCases.HoldDoubles;
const
  FIRST = 10;
begin
  var Holds: string:= '';
  var Enough: Boolean:= HoldUntilSeen(FIRST,
    function(pMs: Integer): Boolean
    begin
      Holds:= Holds + pMs.ToString + ' ';
      Result:= pMs >= 4 * FIRST;
    end);
  Assert.IsTrue(Enough);
  Assert.AreEqual('10 20 40 ', Holds);
  Holds:= '';
  Assert.IsFalse(HoldUntilSeen(FIRST,
    function(pMs: Integer): Boolean
    begin
      Holds:= Holds + pMs.ToString + ' ';
      Result:= False;
    end), 'control: never enough');
  Assert.AreEqual('10 20 40 80 160 ', Holds);
end;

procedure TDLUnderLoadCases.WaitUntilLooks;
const
  LIMIT_MS = 60;
  STEP_MS = 5;
  GOOD_LOOK = 3;
begin
  var Looks: Integer:= 0;
  Assert.IsTrue(TDLUnderLoad.WaitUntil('planted',
    function: Boolean
    begin
      Inc(Looks);
      Result:= Looks = GOOD_LOOK;
    end, LIMIT_MS * LIMIT_MS, STEP_MS));
  Assert.AreEqual(GOOD_LOOK, Looks, 'no look after the good one');
  var Began: UInt64:= GetTickCount64;
  Assert.IsFalse(TDLUnderLoad.WaitUntil('planted', function: Boolean begin Result:= False; end, LIMIT_MS, STEP_MS), 'control: never true');
  Assert.IsTrue(GetTickCount64 - Began >= LIMIT_MS, 'the limit is waited for');
end;

procedure TDLUnderLoadCases.LoadIsAPercentage;
const
  BUSY_MS = 200;
begin
  var Span: TDLCpuSpan:= TDLCpuSpan.Start;
  var Until_: UInt64:= GetTickCount64 + BUSY_MS;
  while GetTickCount64 < Until_ do;  // dl:ok empty-loop-body@440a -- REVIEWED 2026-12-28 TESTS311: it has to keep a processor busy
  var P: Double:= Span.Percent;
  Assert.IsTrue((P > 0) and (P <= 100), FloatToStr(P));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLUnderLoadCases);

end.
