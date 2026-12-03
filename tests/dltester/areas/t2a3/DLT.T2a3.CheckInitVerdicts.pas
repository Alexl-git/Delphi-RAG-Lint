unit DLT.T2a3.CheckInitVerdicts;

/// <summary>`check-init` SOLVER verdicts: per case the headline verdict, the exit code and, per judged use (found by
/// its `// USE-...` marker line), the verdict, the reason codes and the witness hops; every MAY case has a SET twin.
/// Controls: init-order-hazard findings on solve-initorder are MAY + writer-later-unit at that read, the swapped twin
/// has none, and a flipped expectation is reported by the comparator.</summary>
/// <remarks>Twin of tests\autotest\run_check_init_verdicts.ps1 in its `cli` mode: the answers come from the verb
/// `check-init &lt;QName&gt; --db &lt;db&gt; --json` in-process, not from the compiled SolveDriver (the driver
/// prints the same HbAnswerJson). The driver-only checks (byte-identical second run, CLI-equals-driver) are not
/// twinned. 23 cases x 2 checks + 9 fixture index checks (one test) + 3 positive-control tests + 1 comparator control.
/// Category t2a3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2a3.Hb;

type
  /// <summary>run_check_init_verdicts.ps1 twin (cli mode).</summary>
  [TestFixture]
  [Category('t2a3')]
  TDLT2a3CheckInitVerdictsTest = class
  strict private
    FWork: string;
    FSuite: TDLHbSuite;
    function HazardFindings(const pFix: string): TArray<string>;
  public
    /// <summary>Copies and indexes every fixture once, then asks every case once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the suite and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Every fixture indexes with exit 0.</summary>
    [Test] procedure FixturesIndexed;
    /// <summary>The case table holds the 23 cases of the runner.</summary>
    [Test] procedure CaseTableComplete;
    /// <summary>Per case: verdict, limits, reasons, summary, budget and every judged use match exactly.</summary>
    /// <param name="pIndex">Index into the case table.</param>
    [Test]
    [TestCase('initorder MAY', '0')] [TestCase('initorder swapped SET', '1')] [TestCase('callchain SET', '2')]
    [TestCase('callchain if MAY', '3')] [TestCase('budget 1 MAY', '4')] [TestCase('virtual all SET', '5')]
    [TestCase('virtual part MAY', '6')] [TestCase('indirect MAY', '7')] [TestCase('direct SET', '8')]
    [TestCase('mainblock SET', '9')] [TestCase('mainblock late MAY', '10')] [TestCase('recursion must SET', '11')]
    [TestCase('recursion loop SET', '12')] [TestCase('recursion base MAY', '13')] [TestCase('unknown callee', '14')]
    [TestCase('callee-reads marker', '15')] [TestCase('callee-sets marker', '16')] [TestCase('RTL exempt', '17')]
    [TestCase('config reads', '18')] [TestCase('config sets', '19')] [TestCase('config QName key needs the qualifier', '20')]
    [TestCase('config bad value ignored', '21')] [TestCase('line marker beats config', '22')]
    procedure CaseExact(pIndex: Integer);
    /// <summary>Per case: the exit code is the expected one (SET -> 0, otherwise 1).</summary>
    /// <param name="pIndex">Index into the case table.</param>
    [Test]
    [TestCase('initorder MAY', '0')] [TestCase('initorder swapped SET', '1')] [TestCase('callchain SET', '2')]
    [TestCase('callchain if MAY', '3')] [TestCase('budget 1 MAY', '4')] [TestCase('virtual all SET', '5')]
    [TestCase('virtual part MAY', '6')] [TestCase('indirect MAY', '7')] [TestCase('direct SET', '8')]
    [TestCase('mainblock SET', '9')] [TestCase('mainblock late MAY', '10')] [TestCase('recursion must SET', '11')]
    [TestCase('recursion loop SET', '12')] [TestCase('recursion base MAY', '13')] [TestCase('unknown callee', '14')]
    [TestCase('callee-reads marker', '15')] [TestCase('callee-sets marker', '16')] [TestCase('RTL exempt', '17')]
    [TestCase('config reads', '18')] [TestCase('config sets', '19')] [TestCase('config QName key needs the qualifier', '20')]
    [TestCase('config bad value ignored', '21')] [TestCase('line marker beats config', '22')]
    procedure CaseExit(pIndex: Integer);
    /// <summary>Positive control: init-order-hazard fires on solve-initorder.</summary>
    [Test] procedure ControlInitOrderHazardFires;
    /// <summary>Positive control: every such finding is a MAY-BE-UNSET use with writer-later-unit at that read.</summary>
    [Test] procedure ControlFindingsAreWriterLaterUnit;
    /// <summary>Twin: init-order-hazard is silent on solve-initorder-swapped.</summary>
    [Test] procedure TwinSwappedIsSilent;
    /// <summary>Comparator control: a flipped verdict is reported.</summary>
    [Test] procedure ControlComparatorReportsFlip;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Engine,
  DLT.Json,
  DLT.WorkDir;

const
  CASE_COUNT: Integer = 23;
  FIX_COUNT: Integer = 9;

function VerdictCases: TArray<TDLHbCase>;
begin
  // Per use: '<file>#<marker>=<VERDICT>|<reasons>|<witness routines root first>' ('*' = not asserted).
  Result:= [
    TDLHb.Mk('initorder MAY', 'solve-initorder', 'siFirst.GCfg', 'MAY-BE-UNSET', 1, [
      'siSecond.pas#USE-DIRECT=MAY-BE-UNSET|writer-later-unit|siSecond.initialization > siSecond.initialization',
      'siFirst.pas#USE-CALL=MAY-BE-UNSET|writer-later-unit|siSecond.initialization > siFirst.ReadCfg > siFirst.ReadCfg']),
    TDLHb.Mk('initorder swapped SET', 'solve-initorder-swapped', 'siFirst.GCfg', 'SET', 0, ['siSecond.pas#USE-DIRECT=SET||',
      'siFirst.pas#USE-CALL=SET||']),
    TDLHb.Mk('callchain SET', 'solve-callchain', 'scData.GData', 'SET', 0, ['scWork.pas#USE-DEEP=SET||']),
    TDLHb.Mk('callchain if MAY', 'solve-callchain', 'scData.GDataIf', 'MAY-BE-UNSET', 1, [
      'scWork.pas#USE-DEEP=MAY-BE-UNSET|writer-conditional|SolveCallChain > scWork.RunAll > scWork.Level1 > scWork.Level2 > scWork.Level3 > scWork.Level3']),
    TDLHb.Mk('budget 1 MAY', 'solve-callchain', 'scData.GData', 'MAY-BE-UNSET', 1, ['scWork.pas#USE-DEEP=MAY-BE-UNSET|*budget*|*'],
      'Max=1~Exhausted=1'),
    TDLHb.Mk('virtual all SET', 'solve-virtual', 'svShapes.GAll', 'SET', 0, ['svShapes.pas#USE-VIRTUAL=SET||']),
    TDLHb.Mk('virtual part MAY', 'solve-virtual', 'svShapes.GPart', 'MAY-BE-UNSET', 1, [
      'svShapes.pas#USE-VIRTUAL=MAY-BE-UNSET|virtual-fanout|SolveVirtual > svShapes.UseShapes > svShapes.UseShapes']),
    TDLHb.Mk('indirect MAY', 'solve-indirect', 'sdHooks.GInd', 'MAY-BE-UNSET', 1, [
      'sdHooks.pas#USE-INDIRECT=MAY-BE-UNSET|escaped-routine,indirect-call|sdHooks.UseViaHook > sdHooks.UseViaHook']),
    TDLHb.Mk('direct SET', 'solve-indirect', 'sdHooks.GDir', 'SET', 0, ['sdHooks.pas#USE-DIRECT=SET||']),
    TDLHb.Mk('mainblock SET', 'solve-mainblock', 'smData.GMain', 'SET', 0, ['smData.pas#USE-MAIN=SET||']),
    TDLHb.Mk('mainblock late MAY', 'solve-mainblock', 'smData.GLate', 'MAY-BE-UNSET', 1, [
      'smData.pas#USE-LATE=MAY-BE-UNSET|writer-after-use-same-routine|SolveMainBlock > smData.UseLate > smData.UseLate']),
    TDLHb.Mk('recursion must SET', 'solve-recursion', 'srRec.GRec', 'SET', 0, ['srRec.pas#USE-REC=SET||']),
    TDLHb.Mk('recursion loop SET', 'solve-recursion', 'srRec.GLoop', 'SET', 0, ['srRec.pas#USE-LOOP=SET||']),
    TDLHb.Mk('recursion base MAY', 'solve-recursion', 'srRec.GBad', 'MAY-BE-UNSET', 1, [
      'srRec.pas#USE-BAD=MAY-BE-UNSET|callee-not-must|SolveRecursion > srRec.UseBad > srRec.UseBad']),
    TDLHb.Mk('unknown callee', 'solve-unknown', 'suData.GUnk', 'UNKNOWN-CALLEE', 1, [
      'SolveUnknown.dpr#CALL-UNKNOWN=MAY-BE-UNSET|soft-writer|SolveUnknown > SolveUnknown',
      'suData.pas#USE-UNK=MAY-BE-UNSET|soft-writer|SolveUnknown > suData.UseAll > suData.UseAll'],
      'Limit=unknown-callee~Reason=unknown-callee~Summary=FillExternal: source not available -- does it set GUnk (by-ref unknown)?*'),
    TDLHb.Mk('callee-reads marker', 'solve-unknown', 'suData.GRead', 'NEVER-SET', 1, ['SolveUnknown.dpr#dl:callee-reads=NEVER-SET||',
      'suData.pas#USE-READ=NEVER-SET||'], 'NoLimit=unknown-callee'),
    TDLHb.Mk('callee-sets marker', 'solve-unknown', 'suData.GSets', 'SET', 0, ['suData.pas#USE-SETS=SET||'], 'NoLimit=unknown-callee'),
    TDLHb.Mk('RTL exempt', 'solve-unknown', 'suData.GExempt', 'NEVER-SET', 1, ['SolveUnknown.dpr#USE-EXEMPT=NEVER-SET||'],
      'NoLimit=unknown-callee'),
    // H-CONFIG: the per-callee answer recorded once per project in _D-RAG\drag-lint-project.json.
    TDLHb.Mk('config reads', 'solve-config', 'scfgData.GCfgRead', 'NEVER-SET', 1, ['SolveConfig.dpr#CALL-READ=NEVER-SET||',
      'scfgData.pas#USE-READ=NEVER-SET||'], 'NoLimit=unknown-callee~NoReason=unknown-callee'),
    TDLHb.Mk('config sets', 'solve-config', 'scfgData.GCfgSet', 'SET', 0, ['scfgData.pas#USE-SET=SET||'], 'NoLimit=unknown-callee'),
    TDLHb.Mk('config QName key needs the qualifier', 'solve-config', 'scfgData.GCfgNone', 'UNKNOWN-CALLEE', 1, [
      'SolveConfig.dpr#CALL-NONE=MAY-BE-UNSET|soft-writer|*', 'scfgData.pas#USE-NONE=MAY-BE-UNSET|soft-writer|*'],
      'Limit=unknown-callee~Reason=unknown-callee~Summary=OtherExternal: source not available -- does it set GCfgNone (by-ref unknown)?*'),
    TDLHb.Mk('config bad value ignored', 'solve-config', 'scfgData.GCfgBogus', 'UNKNOWN-CALLEE', 1, [
      'SolveConfig.dpr#CALL-BOGUS=MAY-BE-UNSET|soft-writer|*', 'scfgData.pas#USE-BOGUS=MAY-BE-UNSET|soft-writer|*'],
      'Limit=unknown-callee'),
    TDLHb.Mk('line marker beats config', 'solve-config', 'scfgData.GCfgMark', 'SET', 0, ['scfgData.pas#USE-MARK=SET||'],
      'NoLimit=unknown-callee')];
end;


function TDLT2a3CheckInitVerdictsTest.HazardFindings(const pFix: string): TArray<string>;
begin
  // 'file:line' of every init-order-hazard finding of a fixture DB.
  Result:= nil;
  var Raw: string:= TDLEngine.Run(['lint-all', '--db', FSuite.DbOf(pFix), '--rule', 'init-order-hazard', '--format', 'json'], FWork).StdOut;
  var B: Integer:= Raw.IndexOf('[');
  if B < 0 then
    Exit;
  for var F: TDLFinding in TDLJson.Findings(Raw.Substring(B)).Items do
    if F.Rule = 'init-order-hazard' then
      Result:= Result + [TPath.GetFileName(F.FilePath) + ':' + F.StartLine.ToString];
end;

procedure TDLT2a3CheckInitVerdictsTest.SetupFixture;
var
  Opts: TDLHbOpts;
begin
  FWork:= TDLWorkDir.New('t2a3-verdicts');
  Opts:= Default(TDLHbOpts);
  Opts.Recursive:= True;
  FSuite:= TDLHbSuite.Create(FWork, VerdictCases, Opts);
end;

procedure TDLT2a3CheckInitVerdictsTest.TearDownFixture;
begin
  FSuite.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a3CheckInitVerdictsTest.FixturesIndexed;
begin
  Assert.AreEqual<Integer>(FIX_COUNT, Length(FSuite.Fixtures), 'fixture count');
  Assert.AreEqual('', FSuite.IndexBad, 'fixtures whose index did not exit 0');
end;

procedure TDLT2a3CheckInitVerdictsTest.CaseTableComplete;
begin
  Assert.AreEqual<Integer>(CASE_COUNT, Length(FSuite.Cases), 'case count');
end;

procedure TDLT2a3CheckInitVerdictsTest.CaseExact(pIndex: Integer);
begin
  Assert.AreEqual('', FSuite.Exact(pIndex), FSuite.Cases[pIndex].Name + ': ' + FSuite.Cases[pIndex].Target + ' exact');
end;

procedure TDLT2a3CheckInitVerdictsTest.CaseExit(pIndex: Integer);
begin
  Assert.AreEqual(FSuite.Cases[pIndex].WantExit, FSuite.Codes[pIndex], FSuite.Cases[pIndex].Name + ': exit');
end;

procedure TDLT2a3CheckInitVerdictsTest.ControlInitOrderHazardFires;
begin
  var F: TArray<string>:= HazardFindings('solve-initorder');
  Assert.IsTrue(Length(F) >= 1, 'findings=' + Length(F).ToString);
end;

procedure TDLT2a3CheckInitVerdictsTest.ControlFindingsAreWriterLaterUnit;
begin
  var V: TJSONValue:= TJSONObject.ParseJSONValue(FSuite.Texts[0]);
  try
    var UseArr: TJSONArray:= (V as TJSONObject).GetValue('uses') as TJSONArray;
    for var Spot: string in HazardFindings('solve-initorder') do
    begin
      var Ok: Boolean:= False;
      for var U: TJSONValue in UseArr do
      begin
        var O: TJSONObject:= U as TJSONObject;
        var IsMay: Boolean:= O.GetValue<string>('verdict', '') = 'MAY-BE-UNSET';
        var Later: Boolean:= False;
        for var R: string in TDLHb.Strings(O.GetValue('reasons')) do
          Later:= Later or (R = 'writer-later-unit');
        if IsMay and Later then
        begin
          Ok:= Ok or (TPath.GetFileName(O.GetValue<string>('file', '')) + ':' + O.GetValue<Integer>('line', 0).ToString = Spot);
          if O.GetValue('witness') is TJSONArray then
            for var W: TJSONValue in (O.GetValue('witness') as TJSONArray) do
              Ok:= Ok or (TPath.GetFileName((W as TJSONObject).GetValue<string>('file', '')) + ':'
                + (W as TJSONObject).GetValue<Integer>('line', 0).ToString = Spot);
        end;
      end;
      Assert.IsTrue(Ok, Spot + ' is not MAY-BE-UNSET with writer-later-unit');
    end;
  finally
    V.Free;
  end;
end;

procedure TDLT2a3CheckInitVerdictsTest.TwinSwappedIsSilent;
begin
  Assert.AreEqual<Integer>(0, Length(HazardFindings('solve-initorder-swapped')), 'init-order-hazard findings on the swapped twin');
end;

procedure TDLT2a3CheckInitVerdictsTest.ControlComparatorReportsFlip;
begin
  var Flip: TDLHbCase:= FSuite.Cases[0];
  Flip.Verdict:= (if Flip.Verdict = 'SET' then 'MAY-BE-UNSET' else 'SET');
  Assert.IsTrue(Length(FSuite.CompareWith(Flip, 0)) >= 1, 'a flipped verdict was not reported');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a3CheckInitVerdictsTest);

end.