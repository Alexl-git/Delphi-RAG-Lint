unit DLT.T2a4.CoherenceSummary;

/// <summary>The reconcile-project coherence summary ATTRIBUTES its causes (notIndexed / indexStale / compileStale sum to
/// incoherent), a cause FIRES when its condition holds, ZEROS are reachable on a second run, and the --json object keeps
/// `incoherent` and gains the three causes.</summary>
/// <remarks>Twin of tests\autotest\run_coherence_summary.ps1 (11 checks -> 11 tests, same expectations; fixture
/// tests\fixtures\reconcile). The three runs are sequential state and happen once in SetupFixture. Category t2a4.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework;

type
  /// <summary>The counters of one `coherence:` summary line.</summary>
  TCoherence = record
    /// <summary>True when the line matched the expected shape.</summary>
    Found: Boolean;
    /// <summary>Counter members.</summary>
    Members: Integer;
    /// <summary>Counter incoherent.</summary>
    Incoherent: Integer;
    /// <summary>Counter notIndexed.</summary>
    NotIndexed: Integer;
    /// <summary>Counter indexStale.</summary>
    IndexStale: Integer;
    /// <summary>Counter compileStale.</summary>
    CompileStale: Integer;
    /// <summary>Counter scanned.</summary>
    Scanned: Integer;
  end;

  /// <summary>run_coherence_summary.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a4')]
  TDLT2a4CoherenceSummaryTest = class
  strict private
    FWork: string;
    FDb: string;
    FC1: TCoherence;
    FC2: TCoherence;
    FC3: TCoherence;
    FJson: TJSONValue;
    function Reconcile: string;
    function Counters(const pText: string): TCoherence;
    function CoherenceObj: TJSONObject;
  public
    /// <summary>Stages the fixture, indexes it and runs the three reconcile passes and the --json pass.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The summary reports all three causes.</summary>
    [Test] procedure SummaryReportsCauses;
    /// <summary>Run 1: the causes SUM to incoherent.</summary>
    [Test] procedure Run1CausesSum;
    /// <summary>Run 1: compile-stale FIRES on a never-compiled index.</summary>
    [Test] procedure Run1CompileStaleFires;
    /// <summary>Run 2: a coherent project prints ZEROS.</summary>
    [Test] procedure Run2ZerosReachable;
    /// <summary>Run 2: scanned counts REAL rescans, not members.</summary>
    [Test] procedure Run2ScannedZero;
    /// <summary>Run 3: a touched member is INDEX-stale.</summary>
    [Test] procedure Run3TouchedIsIndexStale;
    /// <summary>Run 3: it is not misattributed to not-indexed.</summary>
    [Test] procedure Run3NotMisattributed;
    /// <summary>Run 3: the causes SUM to incoherent.</summary>
    [Test] procedure Run3CausesSum;
    /// <summary>json stdout is ONE valid object.</summary>
    [Test] procedure JsonIsOneObject;
    /// <summary>json keeps `incoherent` (existing consumers).</summary>
    [Test] procedure JsonKeepsIncoherent;
    /// <summary>json carries the three causes.</summary>
    [Test] procedure JsonCarriesCauses;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.FX,
  DLT.WorkDir,
  DLT.T2a4.Common;

function TDLT2a4CoherenceSummaryTest.Reconcile: string;
begin
  var R: TDLRunResult:= TDLEngine.Run(['reconcile-project', TPath.Combine(FWork, 'App.dpr'), '--db', FDb], FWork);
  Result:= R.StdOut + R.StdErr;
end;

function TDLT2a4CoherenceSummaryTest.Counters(const pText: string): TCoherence;
begin
  Result:= Default(TCoherence);
  var M: TMatch:= TRegEx.Match(pText, 'coherence:\s*members=(\d+)\s+incoherent=(\d+)\s+\(notIndexed=(\d+)\s+indexStale=(\d+)\s+compileStale=(\d+)\)\s+scanned=(\d+)');
  if not M.Success then Exit;
  Result.Found:= True;
  Result.Members:= StrToInt(M.Groups[1].Value);
  Result.Incoherent:= StrToInt(M.Groups[2].Value);
  Result.NotIndexed:= StrToInt(M.Groups[3].Value);
  Result.IndexStale:= StrToInt(M.Groups[4].Value);
  Result.CompileStale:= StrToInt(M.Groups[5].Value);
  Result.Scanned:= StrToInt(M.Groups[6].Value);
end;

function TDLT2a4CoherenceSummaryTest.CoherenceObj: TJSONObject;
begin
  Result:= nil;
  if FJson is TJSONObject then
    Result:= TJSONObject(FJson).GetValue('coherence') as TJSONObject;
end;

procedure TDLT2a4CoherenceSummaryTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('cohsum');
  for var N: string in ['App.dpr', 'App.dproj', 'uData_20240101.pas', 'uFoo_OLD_20230828.pas', 'uHelper.pas', 'uMain.pas', 'uOrphan.pas'] do
    TDLWorkDir.CopyInto(TFX.Fixture('tests\fixtures\reconcile\' + N), FWork);
  FDb:= TPath.Combine(FWork, 't.sqlite');
  TDLEngine.Run(['index', FWork, '--db', FDb], FWork);
  FC1:= Counters(Reconcile);
  FC2:= Counters(Reconcile);
  TFile.SetLastWriteTime(TPath.Combine(FWork, 'uMain.pas'), Now);
  FC3:= Counters(Reconcile);
  FJson:= TT2a.Parse(TDLEngine.Run(['reconcile-project', TPath.Combine(FWork, 'App.dpr'), '--db', FDb, '--json'], FWork).StdOut);
end;

procedure TDLT2a4CoherenceSummaryTest.TearDownFixture;
begin
  FJson.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a4CoherenceSummaryTest.SummaryReportsCauses;
begin
  Assert.IsTrue(FC1.Found, 'coherence line did not match the expected shape');
end;

procedure TDLT2a4CoherenceSummaryTest.Run1CausesSum;
begin
  Assert.IsTrue(FC1.Found and (FC1.NotIndexed + FC1.IndexStale + FC1.CompileStale = FC1.Incoherent),
    Format('%d+%d+%d vs %d', [FC1.NotIndexed, FC1.IndexStale, FC1.CompileStale, FC1.Incoherent]));
end;

procedure TDLT2a4CoherenceSummaryTest.Run1CompileStaleFires;
begin
  Assert.IsTrue(FC1.CompileStale > 0, 'compileStale=' + FC1.CompileStale.ToString);
end;

procedure TDLT2a4CoherenceSummaryTest.Run2ZerosReachable;
begin
  Assert.IsTrue(FC2.Found and (FC2.Incoherent = 0) and (FC2.CompileStale = 0) and (FC2.IndexStale = 0) and (FC2.NotIndexed = 0),
    Format('incoherent=%d compileStale=%d', [FC2.Incoherent, FC2.CompileStale]));
end;

procedure TDLT2a4CoherenceSummaryTest.Run2ScannedZero;
begin
  Assert.IsTrue(FC2.Found and (FC2.Scanned = 0), 'scanned=' + FC2.Scanned.ToString);
end;

procedure TDLT2a4CoherenceSummaryTest.Run3TouchedIsIndexStale;
begin
  Assert.IsTrue(FC3.Found and (FC3.IndexStale >= 1), 'indexStale=' + FC3.IndexStale.ToString);
end;

procedure TDLT2a4CoherenceSummaryTest.Run3NotMisattributed;
begin
  Assert.IsTrue(FC3.Found and (FC3.NotIndexed = 0), 'notIndexed=' + FC3.NotIndexed.ToString);
end;

procedure TDLT2a4CoherenceSummaryTest.Run3CausesSum;
begin
  Assert.IsTrue(FC3.Found and (FC3.NotIndexed + FC3.IndexStale + FC3.CompileStale = FC3.Incoherent), 'sum');
end;

procedure TDLT2a4CoherenceSummaryTest.JsonIsOneObject;
begin
  Assert.IsTrue(FJson is TJSONObject, 'stdout holds one JSON object');
end;

procedure TDLT2a4CoherenceSummaryTest.JsonKeepsIncoherent;
begin
  Assert.IsTrue((CoherenceObj <> nil) and (CoherenceObj.GetValue('incoherent') <> nil), 'coherence.incoherent present');
end;

procedure TDLT2a4CoherenceSummaryTest.JsonCarriesCauses;
begin
  var O: TJSONObject:= CoherenceObj;
  Assert.IsTrue((O <> nil) and (O.GetValue('notIndexed') <> nil) and (O.GetValue('indexStale') <> nil) and (O.GetValue('compileStale') <> nil),
    'the three causes are present');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a4CoherenceSummaryTest);

end.
