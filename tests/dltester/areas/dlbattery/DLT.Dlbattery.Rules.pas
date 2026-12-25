unit DLT.Dlbattery.Rules;

/// <summary>The rules by which DLBattery.exe judges a run: engine mode, exit code, test counts, window stations, CPU load.</summary>
/// <remarks>White-box, no child process. Category dlbattery.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The judging rules.</summary>
  [TestFixture]
  [Category('dlbattery')]
  TDLTDlbatteryRulesTest = class
  public
    /// <summary>--exe selects exe mode, in a full and in a narrowed run and over the environment. Controls: an explicit --engine-mode wins; without --exe a narrowed run is inproc, a full one exe.</summary>
    [Test] procedure NamedEngineMeansExeMode;
    /// <summary>--strict-inputs turns a green run with a missing input red. Controls: without the switch it stays green, and with it a complete run is green.</summary>
    [Test] procedure StrictInputsIsRedWhenIncomplete;
    /// <summary>A run in which nothing passed is not green, however many were skipped. Controls: one pass is green, one failure or timeout red.</summary>
    [Test] procedure SkipsAloneAreNoPass;
    /// <summary>Tests are counted from the test cases, not from the totals line of the result file; a DLT.Skip line makes a case a skip; only the planted ignored test may be Ignored.</summary>
    [Test] procedure CasesAreCountedOnce;
    /// <summary>A name is read back as the tester wrote it, whatever entity the XML uses, so the DLT.Skip line of a test with an apostrophe finds it and the skip is not counted as a pass. Control: an escaped ampersand is decoded once.</summary>
    [Test] procedure EscapedNameKeepsItsSkip;
    /// <summary>A result file that was cut off is not complete.</summary>
    [Test] procedure CutOffFileIsNotComplete;
    /// <summary>An area with a unit that uses the window driver gets its own window station; one that only mentions windows does not.</summary>
    [Test] procedure GuiAreasAreFoundByTheirUses;
    /// <summary>The load is the average of the window: with nine readings at 10 % and a last one at 100 % it is 19 %, not 100 %. Control: two readings close together give no answer.</summary>
    [Test] procedure LoadIsAnAverage;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  DLB.Battery,
  DLB.Load,  // dl:ok uses-global-census@b5f5 -- REVIEWED 2026-12-24 PSINFRA26: the unit owns these constants; a second copy would drift
  DLB.Tester,  // dl:ok uses-global-census@fa7e -- REVIEWED 2026-12-24 PSINFRA26: the unit owns these constants; a second copy would drift
  DLB.TestXml,
  DLT.Temp;

procedure TDLTDlbatteryRulesTest.NamedEngineMeansExeMode;
begin
  var Full: TDLBTestOptions:= TDLBTestOptions.Defaults('');
  var Narrow: TDLBTestOptions:= Full;
  Narrow.Include:= ['selftest'];
  Assert.AreEqual('inproc', TDLBTesterRun.ResolveMode(Narrow, ''), 'control: narrowed, no engine named');
  Assert.AreEqual('exe', TDLBTesterRun.ResolveMode(Full, ''), 'control: full run');
  Assert.AreEqual('inproc', TDLBTesterRun.ResolveMode(Full, 'inproc'), 'control: the environment decides when nothing is named');
  Narrow.Exe:= 'x\drag-lint.exe';
  Assert.AreEqual('exe', TDLBTesterRun.ResolveMode(Narrow, ''), 'narrowed run with --exe');
  Assert.AreEqual('exe', TDLBTesterRun.ResolveMode(Narrow, 'inproc'), '--exe is stronger than the environment');
  Narrow.EngineMode:= 'inproc';
  Assert.AreEqual('inproc', TDLBTesterRun.ResolveMode(Narrow, ''), 'control: an explicit --engine-mode wins');
end;

function Counts(pPass, pFail, pTimeOut, pSkip: Integer): TDLBCounts;
begin
  Result:= Default(TDLBCounts);
  Result.Pass:= pPass;
  Result.Fail:= pFail;
  Result.TimeOut:= pTimeOut;
  Result.Skip:= pSkip;
end;

procedure TDLTDlbatteryRulesTest.StrictInputsIsRedWhenIncomplete;
begin
  var Opt: TDLBOptions;
  Assert.AreEqual('', TDLBOptions.Parse(['--strict-inputs'], Opt));
  Assert.IsTrue(Opt.StrictInputs and not TDLBOptions.Defaults.StrictInputs, 'the switch sets the option, which is off by default');
  Assert.AreEqual(1, Counts(5, 0, 0, 1).ExitCode(True, True, True), 'incomplete and strict');
  Assert.AreEqual(0, Counts(5, 0, 0, 1).ExitCode(True, True, False), 'control: incomplete, not strict');
  Assert.AreEqual(0, Counts(5, 0, 0, 1).ExitCode(True, False, True), 'control: complete and strict');
end;

procedure TDLTDlbatteryRulesTest.SkipsAloneAreNoPass;
begin
  Assert.AreEqual(DLB_EXIT_SKIP, Counts(0, 0, 0, 3).ExitCode(True, False, False), 'only skips');
  Assert.AreEqual(0, Counts(1, 0, 0, 3).ExitCode(True, False, False), 'control: one pass');
  Assert.AreEqual(1, Counts(1, 1, 0, 3).ExitCode(True, False, False), 'control: a failure');
  Assert.AreEqual(1, Counts(1, 0, 1, 0).ExitCode(True, False, False), 'control: a timeout');
end;

procedure TDLTDlbatteryRulesTest.CasesAreCountedOnce;
const
  XML = '<?xml version="1.0"?><test-results name="t.exe" total="4" errors="0" failures="1"><test-suite type="Fixture" name="TFoo"><results>' +
    '<test-case name="NothingFAILs" executed="True" result="Success" success="True" time="0.1" />' +
    '<test-case name="Skipped" executed="True" result="Success" success="True" time="0.1" />' +
    '<test-case name="Broken" executed="True" result="Failure" success="False" time="0.1"><failure><message><![CDATA[a > b'#13#10'c]]></message></failure></test-case>' +
    '<test-case name="Off" executed="False" result="Ignored" /></results></test-suite></test-results>';
begin
  var Cases: TArray<TDLBTestCase>:= TDLBTestXml.Cases(XML, 'DLT.Skip: TFoo.Skipped'#9'SKIP: no data'#13#10);
  Assert.AreEqual(4, Integer(Length(Cases)), 'one entry per test case, the totals line adds none');
  Assert.IsTrue(Cases[0].Verdict = tvPass, 'a pass stays a pass when its name says FAIL');
  Assert.IsTrue(Cases[1].Verdict = tvSkip, 'the stderr line makes it a skip');
  Assert.AreEqual('SKIP: no data', Cases[1].Text);
  Assert.IsTrue(Cases[2].Verdict = tvFail);
  Assert.AreEqual('a > b c', Cases[2].Text, 'the message, on one line');
  Assert.IsTrue(Cases[3].Verdict = tvFail, 'an ignored test is not a pass');
  var Planted: string:= StringReplace(XML.Replace('"TFoo"', '"TDLParityPlantedTest"'), '"Off"', '"PlantedIgnored"', []);
  Assert.IsTrue(TDLBTestXml.Cases(Planted, '')[3].Verdict = tvPass, 'control: the one planted ignored test');
end;

procedure TDLTDlbatteryRulesTest.EscapedNameKeepsItsSkip;
const
  XML = '<test-results><test-suite name="TFoo"><results><test-case name="table&#39;s &#x3C;*&gt; &amp;#39;" result="Success" success="True" />' +
    '</results></test-suite></test-results>';
  NAME = 'TFoo.table''s <*> &#39;';
begin
  var Cases: TArray<TDLBTestCase>:= TDLBTestXml.Cases(XML, 'DLT.Skip: ' + NAME + #9'SKIP: no data'#13#10);
  Assert.AreEqual(1, Integer(Length(Cases)));
  Assert.AreEqual(NAME, Cases[0].Name);
  Assert.IsTrue(Cases[0].Verdict = tvSkip, 'a skip, not a pass');
end;

procedure TDLTDlbatteryRulesTest.CutOffFileIsNotComplete;
begin
  Assert.IsFalse(TDLBTestXml.Complete('<test-results><test-suite>'));
  Assert.IsFalse(TDLBTestXml.Complete(''));
  Assert.IsTrue(TDLBTestXml.Complete('<test-results></test-results>'#13#10), 'control');
end;

procedure TDLTDlbatteryRulesTest.GuiAreasAreFoundByTheirUses;
const
  { in two parts, like the unit name below: the driver reads the area sources as text, and this unit is no such area }
  AREA = 'unit %0:s;'#13#10'interface'#13#10'uses %1:s;'#13#10'type [Category' + '(''%0:s'')] T = class end;'#13#10'implementation end.'#13#10;
begin
  var Dir: string:= TDLTemp.NewTestDir('Dlbattery', 'gui');
  for var A: TArray<string> in [TArray<string>.Create('wins', 'DLT.Paths, DLT.Gui' + 'Driver'), TArray<string>.Create('plain', 'DLT.Paths')] do
  begin
    TDLTemp.EnsureDir(TPath.Combine(Dir, A[0]));
    TFile.WriteAllText(TPath.Combine(Dir, A[0] + '\' + A[0] + '.pas'), Format(AREA, [A[0], A[1]]), TEncoding.ASCII);
  end;
  Assert.AreEqual('wins', string.Join(',', TDLBTesterRun.GuiCategories(Dir)));
end;

procedure TDLTDlbatteryRulesTest.LoadIsAnAverage;
const
  STEP_MS = 2000;
  STEP_TOTAL = 1000;
  READINGS = 10;
begin
  var Load: TDLBLoad:= TDLBLoad.Create(DLB_LOAD_WINDOW_MS);
  try
    Assert.IsTrue(Load.WindowPercent < 0, 'control: one reading is no answer');
    var S: TDLBCpuSample;
    { later than the real reading the constructor took by more than the window }
    S.AtMs:= Int64(GetTickCount64) + 10 * DLB_LOAD_WINDOW_MS;
    S.Idle:= 0;
    S.Total:= High(Integer);
    Load.Add(S);
    for var I: Integer:= 1 to READINGS do
    begin
      Inc(S.AtMs, STEP_MS);
      Inc(S.Total, STEP_TOTAL);
      if I < READINGS then Inc(S.Idle, STEP_TOTAL * 9 div 10); { 10 % busy; the last step 100 % }
      Load.Add(S);
    end;
    Assert.AreEqual(19.0, Load.WindowPercent, 0.01, 'average of nine steps at 10 % and one at 100 %');
    Assert.Contains(Load.Text, 'average of the last 20 s');
  finally
    Load.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTDlbatteryRulesTest);

end.
