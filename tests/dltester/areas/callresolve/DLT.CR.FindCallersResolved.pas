unit DLT.CR.FindCallersResolved;

/// <summary>`query find-callers --resolved --json` groups callers by their resolved target
/// (field / param / local / Self receivers), tags every row certain|ambiguous and keeps the
/// plain name-based list unchanged without --resolved.</summary>
/// <remarks>Twin of tests\callresolve\run_find_callers_resolved.ps1 (13 checks -> 13 tests, same
/// expectations; fixture fixtures\receivers.pas). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.CR.G3Util;

type
  /// <summary>run_find_callers_resolved.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrFindCallersResolvedTest = class
  strict private
    FWork: string;
    FPlain: string;
    FJson: string;
    FRows: TArray<TG3Caller>;
    function CountOf(const pTarget, pCallerPart: string): Integer;
  public
    /// <summary>Indexes the fixture; runs find-callers plain and --resolved --json once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Without --resolved: still returns caller(s) (name-based, unchanged).</summary>
    [Test] procedure PlainStillReturnsCallers;
    /// <summary>Without --resolved: no target_qname grouping marker.</summary>
    [Test] procedure PlainHasNoTargetMarker;
    /// <summary>Without --resolved: no confidence tagging.</summary>
    [Test] procedure PlainHasNoConfidence;
    /// <summary>--resolved --json parses as a JSON array.</summary>
    [Test] procedure JsonIsArray;
    /// <summary>At least 4 resolved callers.</summary>
    [Test] procedure AtLeastFourResolved;
    /// <summary>TAlpha.Run has at least 2 resolved callers (field + param).</summary>
    [Test] procedure AlphaHasTwoCallers;
    /// <summary>TBeta.Run has at least 1 resolved caller (typed local).</summary>
    [Test] procedure BetaHasCaller;
    /// <summary>TCaller.Run has at least 1 resolved caller (Self/bare).</summary>
    [Test] procedure CallerRunHasCaller;
    /// <summary>ViaField lands under TAlpha.Run and not TBeta/TCaller.</summary>
    [Test] procedure ViaFieldUnderAlpha;
    /// <summary>ViaParam lands under TAlpha.Run and not TBeta/TCaller.</summary>
    [Test] procedure ViaParamUnderAlpha;
    /// <summary>ViaLocal lands under TBeta.Run and not TAlpha/TCaller.</summary>
    [Test] procedure ViaLocalUnderBeta;
    /// <summary>Every resolved caller is tagged certain|ambiguous.</summary>
    [Test] procedure ConfidenceTagged;
    /// <summary>Every row has caller_qname, file, confidence and target_qname.</summary>
    [Test] procedure RowsHaveRequiredFields;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.Engine,
  DLT.WorkDir;

function TDLCrFindCallersResolvedTest.CountOf(const pTarget, pCallerPart: string): Integer;
begin
  Result:= 0;
  for var R: TG3Caller in FRows do
    if (R.TargetQName = pTarget) and ((pCallerPart = '') or R.CallerQName.Contains(pCallerPart)) then
      Inc(Result);
end;

procedure TDLCrFindCallersResolvedTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('fcresolved', ['receivers.pas'], Src);
  var Db: string:= TPath.Combine(FWork, 'receivers.sqlite');
  TCR.Index(Src, Db, FWork);
  FPlain:= TDLEngine.Run(['query', 'find-callers', '--name', 'Run', '--db', Db], FWork).StdOut;
  FJson:= TDLEngine.Run(['query', 'find-callers', '--name', 'Run', '--resolved', '--json', '--db', Db], FWork).StdOut;
  FRows:= TG3.FindCallers(Db, FWork, 'Run');
end;

procedure TDLCrFindCallersResolvedTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrFindCallersResolvedTest.PlainStillReturnsCallers;
begin
  Assert.IsTrue(FPlain.Contains('caller(s)') and not FPlain.Contains('caller(0)'), FPlain);
end;

procedure TDLCrFindCallersResolvedTest.PlainHasNoTargetMarker;
begin
  Assert.IsFalse(FPlain.Contains('target_qname'), FPlain);
end;

procedure TDLCrFindCallersResolvedTest.PlainHasNoConfidence;
begin
  Assert.IsFalse(FPlain.Contains('certain') or FPlain.Contains('ambiguous'), FPlain);
end;

procedure TDLCrFindCallersResolvedTest.JsonIsArray;
begin
  Assert.IsTrue(FJson.Trim.StartsWith('['), FJson);
end;

procedure TDLCrFindCallersResolvedTest.AtLeastFourResolved;
begin
  Assert.IsTrue(Length(FRows) >= 4, 'rows: ' + IntToStr(Length(FRows)));  // dl:ok magic-literal@1b8a -- REVIEWED 2026-12-03 DTEST1a: minimum caller count from the old runner check
end;

procedure TDLCrFindCallersResolvedTest.AlphaHasTwoCallers;
begin
  Assert.IsTrue(CountOf('receivers.TAlpha.Run', '') >= 2, 'alpha callers: ' + IntToStr(CountOf('receivers.TAlpha.Run', '')));
end;

procedure TDLCrFindCallersResolvedTest.BetaHasCaller;
begin
  Assert.IsTrue(CountOf('receivers.TBeta.Run', '') >= 1, 'beta callers: ' + IntToStr(CountOf('receivers.TBeta.Run', '')));
end;

procedure TDLCrFindCallersResolvedTest.CallerRunHasCaller;
begin
  Assert.IsTrue(CountOf('receivers.TCaller.Run', '') >= 1, 'TCaller callers: ' + IntToStr(CountOf('receivers.TCaller.Run', '')));
end;

procedure TDLCrFindCallersResolvedTest.ViaFieldUnderAlpha;
begin
  Assert.IsTrue(CountOf('receivers.TAlpha.Run', 'ViaField') >= 1, 'not under TAlpha.Run');
  Assert.AreEqual(0, CountOf('receivers.TBeta.Run', 'ViaField'), 'leaked under TBeta.Run');
  Assert.AreEqual(0, CountOf('receivers.TCaller.Run', 'ViaField'), 'leaked under TCaller.Run');
end;

procedure TDLCrFindCallersResolvedTest.ViaParamUnderAlpha;
begin
  Assert.IsTrue(CountOf('receivers.TAlpha.Run', 'ViaParam') >= 1, 'not under TAlpha.Run');
  Assert.AreEqual(0, CountOf('receivers.TBeta.Run', 'ViaParam'), 'leaked under TBeta.Run');
  Assert.AreEqual(0, CountOf('receivers.TCaller.Run', 'ViaParam'), 'leaked under TCaller.Run');
end;

procedure TDLCrFindCallersResolvedTest.ViaLocalUnderBeta;
begin
  Assert.IsTrue(CountOf('receivers.TBeta.Run', 'ViaLocal') >= 1, 'not under TBeta.Run');
  Assert.AreEqual(0, CountOf('receivers.TAlpha.Run', 'ViaLocal'), 'leaked under TAlpha.Run');
  Assert.AreEqual(0, CountOf('receivers.TCaller.Run', 'ViaLocal'), 'leaked under TCaller.Run');
end;

procedure TDLCrFindCallersResolvedTest.ConfidenceTagged;
begin
  Assert.IsTrue(Length(FRows) > 0, 'positive control: rows were read');
  for var R: TG3Caller in FRows do
    Assert.IsTrue((R.Confidence = 'certain') or (R.Confidence = 'ambiguous'), 'confidence: ' + R.Confidence);
end;

procedure TDLCrFindCallersResolvedTest.RowsHaveRequiredFields;
begin
  Assert.IsTrue(Length(FRows) > 0, 'positive control: rows were read');
  for var R: TG3Caller in FRows do
    Assert.IsTrue((R.CallerQName <> '') and (R.FileName <> '') and (R.TargetQName <> '') and (R.Confidence <> ''), 'row missing a field: ' + R.CallerQName);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrFindCallersResolvedTest);

end.
