unit DLT.V260lintperf26.RunMemos;

/// <summary>2.6 lane LINTPERF26: two questions lint-all asked the index again for every same-named symbol are read
/// once per name. (1) The flow checks: "is the owner of this same-named method a helper, and of which type?" is
/// kept for a run (TFlowChecker.BeginRunMemo). (2) The doc facts: "is this routine name unique?" is kept for a
/// doc-drift run (TDocDrift.BeginRunMemo). The findings and the facts are the same with and without a run.</summary>
/// <remarks>Fixture tests\fixtures\v260\lintperf26\proj: seven owners of a method Fill, one of them a helper of
/// TP26Hid; uP26One and uP26Two make the same calls. Category v260lintperf26.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.Core.Interfaces;

type
  /// <summary>Store reads per name, not per same-named symbol.</summary>
  [TestFixture]
  [Category('v260lintperf26')]
  TDLV260lintperf26RunMemosTest = class
  strict private
    FDir  : string;
    FStore: ISymbolStore;
    function FlowFindings(const pUnit: string): string;
    function CallersOf(const pName: string): string;
  public
    /// <summary>Indexes the fixture project once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Closes the index and drops the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Two units with the same calls: without a run the second unit reads the helper names again, inside a run
    /// it reads none; each unit reports only the call the helper hides, both ways.</summary>
    [Test] procedure HelperNamesReadOncePerRun;
    /// <summary>The unit alone, no run open: a name is still read only once within the unit.</summary>
    [Test] procedure HelperNamesReadOncePerUnitWithoutRun;
    /// <summary>The four routines named Load ask whether the name is unique: four reads with no run open, one inside
    /// a run; Load keeps no callers and the unique OnlyOnce keeps its two, both ways.</summary>
    [Test] procedure LeafNameReadOncePerRun;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Core.Model,
  DRagLint.Storage.SQLite,
  DRagLint.Diagnostics.FlowChecks,
  DRagLint.Doc.Facts,
  DRagLint.Doc.Drift,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  FIXTURE    = 'tests\fixtures\v260\lintperf26';
  UNIT_ONE   = 'uP26One.pas';
  UNIT_TWO   = 'uP26Two.pas';
  RULE       = 'used-before-assignment';
  { the line of `AHid.Fill(Buf[0], 8)` in both units; `ASrc.Fill(Buf[0], 8)` is line 21 }
  WANT_FLOW  = RULE + ':30;';
  SAME_NAMED = 'Load';
  UNIQUE     = 'OnlyOnce';
  WANT_UNIQUE = 'uP26One.LooseOne;uP26Two.LooseTwo;';
  FILL_OWNERS = 7; { TP26HomA..D, TP26Src, TP26Hid, TP26HidHelper }
  LOAD_OWNERS = 4; { TP26HomA..D }

procedure TDLV260lintperf26RunMemosTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v260lintperf26');
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FDir, 'fx'));
  var LDb: string:= TPath.Combine(FDir, 'proj.sqlite');
  var LRun: TDLRunResult:= TDLEngine.Run(['index', TPath.Combine(FDir, 'fx\proj'), '--db', LDb], FDir);
  Assert.IsTrue(TFile.Exists(LDb), 'project index built no DB: ' + LRun.Both);
  FStore:= TSQLiteSymbolStore.Create(LDb, True);
end;

procedure TDLV260lintperf26RunMemosTest.TearDownFixture;
begin
  FStore:= nil;
  TDLWorkDir.Drop(FDir);
end;

/// <summary>The RULE findings of one fixture unit as 'rule:line;', in report order.</summary>
/// <param name="pUnit">The unit's file name.</param>
/// <returns>The findings; '' = none.</returns>
function TDLV260lintperf26RunMemosTest.FlowFindings(const pUnit: string): string;
begin
  Result:= '';
  var LPath: string:= TPath.Combine(FDir, 'fx\proj\' + pUnit);
  var LFileId: Int64:= FStore.FindFileIdByPath(LPath);
  Assert.IsTrue(LFileId > 0, 'not indexed: ' + LPath);
  for var F: TLintFinding in TFlowChecker.Check(LPath, FStore, LFileId) do
    if SameText(F.RuleId, RULE) then Result:= Result + F.RuleId + ':' + F.StartLine.ToString + ';';
end;

/// <summary>Builds the facts of every routine named pName; their callers as 'name;'.</summary>
/// <param name="pName">The routine name.</param>
/// <returns>The callers of all of them; '' = none.</returns>
function TDLV260lintperf26RunMemosTest.CallersOf(const pName: string): string;
begin
  Result:= '';
  for var S: TSymbol in FStore.FindSymbolsByExactName(pName) do
    if S.Kind = skMethod then
      for var R: TDocFactRef in TDocFactsBuilder.Build(FStore, S, Default(TDocHandlesOptions)).CalledFrom do
        Result:= Result + R.Display + ';';  // dl:ok concat-in-loop@011a -- REVIEWED 2026-12-24 LINTPERF26: at most two callers of a small fixture
end;

procedure TDLV260lintperf26RunMemosTest.HelperNamesReadOncePerRun;
begin
  TFlowChecker.ResetHelperNameReads;
  Assert.AreEqual(WANT_FLOW, FlowFindings(UNIT_ONE), 'control: unit one, no run open');
  var LOneUnit: Integer:= TFlowChecker.HelperNameReads;
  Assert.AreEqual(WANT_FLOW, FlowFindings(UNIT_TWO), 'control: unit two, no run open');
  Assert.IsTrue(LOneUnit > 0, 'control: the fixture asks for helper names');
  Assert.AreEqual(2 * LOneUnit, TFlowChecker.HelperNameReads, 'control: no run open, unit two reads the names again');
  TFlowChecker.BeginRunMemo;
  try
    TFlowChecker.ResetHelperNameReads;
    Assert.AreEqual(WANT_FLOW, FlowFindings(UNIT_ONE), 'unit one inside a run');
    Assert.AreEqual(WANT_FLOW, FlowFindings(UNIT_TWO), 'unit two inside a run');
    Assert.AreEqual(LOneUnit, TFlowChecker.HelperNameReads, 'inside a run unit two reads no name again');
  finally
    TFlowChecker.EndRunMemo;
  end;
  TFlowChecker.ResetHelperNameReads;
  Assert.AreEqual(WANT_FLOW, FlowFindings(UNIT_TWO), 'unit two after the run');
  Assert.AreEqual(LOneUnit, TFlowChecker.HelperNameReads, 'EndRunMemo drops what the run kept');
end;

procedure TDLV260lintperf26RunMemosTest.HelperNamesReadOncePerUnitWithoutRun;
begin
  TFlowChecker.ResetHelperNameReads;
  Assert.AreEqual(WANT_FLOW, FlowFindings(UNIT_ONE), 'findings');
  var LReads: Integer:= TFlowChecker.HelperNameReads;
  Assert.IsTrue((LReads > 0) and (LReads <= FILL_OWNERS), Format('%d reads for %d owner names', [LReads, FILL_OWNERS]));
end;

procedure TDLV260lintperf26RunMemosTest.LeafNameReadOncePerRun;
begin
  ResetLeafNameReads;
  Assert.AreEqual('', CallersOf(SAME_NAMED), 'control: an ambiguous name claims no caller, no run open');
  var LOutside: Integer:= LeafNameReads;
  Assert.AreEqual(LOAD_OWNERS, LOutside, 'control: no run open, every routine of the name reads it');
  Assert.AreEqual(WANT_UNIQUE, CallersOf(UNIQUE), 'control: a unique name keeps its callers, no run open');
  TDocDrift.BeginRunMemo;
  try
    ResetLeafNameReads;
    Assert.AreEqual('', CallersOf(SAME_NAMED), 'an ambiguous name inside a run');
    Assert.AreEqual(1, LeafNameReads, 'inside a run the name is read once');
    Assert.AreEqual(WANT_UNIQUE, CallersOf(UNIQUE), 'a unique name inside a run');
  finally
    TDocDrift.EndRunMemo;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV260lintperf26RunMemosTest);

end.
