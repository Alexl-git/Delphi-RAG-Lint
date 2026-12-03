unit DLT.CR.PurgeLocals;

/// <summary>`purge-locals` removes local-var and parameter symbols without changing the resolved call graph
/// (dump-call-edges, find-callers --resolved, find-callees byte-identical), shrinks no more than one page
/// of slack, is idempotent, and reports a JSON object with removed / size_before / size_after.</summary>
/// <remarks>Twin of tests\callresolve\run_purge_locals.ps1 (17 checks -> 17 tests, same expectations,
/// including the MUTATION check that the size predicate can fail: a purged DB grown by two pages).
/// All steps run once in SetupFixture because each depends on the previous. Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_purge_locals.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrPurgeLocalsTest = class
  strict private
    FWork: string;
    FParamBefore: Integer;
    FLocalBefore: Integer;
    FParamAfter: Integer;
    FLocalAfter: Integer;
    FEdgeCountBefore: Integer;
    FPurgeExit: Integer;
    FRemoved: Integer;
    FEdgesBefore: string;
    FEdgesAfter: string;
    FCallersBefore: string;
    FCallersAfter: string;
    FCalleesBefore: string;
    FCalleesAfter: string;
    FSizeBefore: Int64;
    FSizeAfter: Int64;
    FMutantSize: Int64;
    FPurge2Exit: Integer;
    FRemoved2: Integer;
    FJsonOut: string;
    FJsonRemoved: Integer;
    FJsonHasSizes: Boolean;
    function KindCount(const pDb, pName, pKind: string): Integer;
    function RemovedIn(const pText: string; pDefault: Integer): Integer;
    function FileSize(const pPath: string): Int64;
    function WithinSlack(pBefore, pAfter: Int64): Boolean;
  public
    /// <summary>Indexes, captures the call graph, purges twice and probes the JSON form.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>BEFORE: AAlpha present as a parameter.</summary>
    [Test] procedure BeforeParamPresent;
    /// <summary>BEFORE: B present as a local variable.</summary>
    [Test] procedure BeforeLocalPresent;
    /// <summary>BEFORE: call_edges populated (at least 5).</summary>
    [Test] procedure BeforeEdgesPopulated;
    /// <summary>purge-locals exit 0.</summary>
    [Test] procedure PurgeExitsZero;
    /// <summary>purge reported at least 2 rows removed.</summary>
    [Test] procedure PurgeReportedRemoved;
    /// <summary>AFTER: AAlpha (param) gone.</summary>
    [Test] procedure AfterParamGone;
    /// <summary>AFTER: B (local_var) gone.</summary>
    [Test] procedure AfterLocalGone;
    /// <summary>CRITICAL: dump-call-edges identical before and after.</summary>
    [Test] procedure CallEdgesIdentical;
    /// <summary>find-callers --resolved identical before and after.</summary>
    [Test] procedure ResolvedCallersIdentical;
    /// <summary>find-callees identical before and after.</summary>
    [Test] procedure CalleesIdentical;
    /// <summary>DB size not larger than one page after purge and VACUUM.</summary>
    [Test] procedure SizeWithinOnePage;
    /// <summary>MUTATION: the purged DB plus two pages must FAIL the slack predicate.</summary>
    [Test] procedure MutationFailsSlackCheck;
    /// <summary>second purge exit 0 (idempotent).</summary>
    [Test] procedure SecondPurgeExitsZero;
    /// <summary>second purge removed 0 rows.</summary>
    [Test] procedure SecondPurgeRemovedNothing;
    /// <summary>--json parses as an object.</summary>
    [Test] procedure JsonIsAnObject;
    /// <summary>--json removed is at least 2.</summary>
    [Test] procedure JsonRemovedAtLeastTwo;
    /// <summary>--json has size_before and size_after.</summary>
    [Test] procedure JsonHasSizeFields;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Math,
  System.Classes,
  System.RegularExpressions,
  DLT.CR,
  DLT.Engine,
  DLT.WorkDir;

const
  PAGE_SLACK = 4096; // dl:ok large-magic-number -- REVIEWED 2026-12-03 DTEST1a: one SQLite page, the runner's slack
  TWO_PAGES = 8192;  // dl:ok large-magic-number -- REVIEWED 2026-12-03 DTEST1a: two SQLite pages, the runner's mutation growth

function TDLCrPurgeLocalsTest.KindCount(const pDb, pName, pKind: string): Integer;
begin
  Result:= 0;
  var J: string:= TDLEngine.Run(['query', '--name', pName, '--json', '--db', pDb], FWork).StdOut;
  if J.Trim = '' then
    Exit;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(J);
  try
    if V is TJSONArray then
      for var Row: TJSONValue in TJSONArray(V) do
        if (Row is TJSONObject) and (TJSONObject(Row).GetValue<string>('kind', '') = pKind) then
          Inc(Result);
  finally
    V.Free;
  end;
end;

function TDLCrPurgeLocalsTest.RemovedIn(const pText: string; pDefault: Integer): Integer;
begin
  Result:= pDefault;
  var M: TMatch:= TRegEx.Match(pText, '(?:removed|purged)\D*(\d+)');
  if not M.Success then
    M:= TRegEx.Match(pText, '(\d+)\D*(?:removed|purged)');
  if M.Success then
    Result:= StrToInt(M.Groups[1].Value);
end;

function TDLCrPurgeLocalsTest.FileSize(const pPath: string): Int64;
begin
  var S: TFileStream:= TFileStream.Create(pPath, fmOpenRead or fmShareDenyNone);
  try
    Result:= S.Size;
  finally
    S.Free;
  end;
end;

function TDLCrPurgeLocalsTest.WithinSlack(pBefore, pAfter: Int64): Boolean;
begin
  Result:= pAfter <= pBefore + PAGE_SLACK;
end;

procedure TDLCrPurgeLocalsTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('purgelocals', ['receivers.pas'], Src);
  var Db: string:= TPath.Combine(FWork, 'receivers.sqlite');
  TCR.Index(Src, Db, FWork);
  FParamBefore:= KindCount(Db, 'AAlpha', 'param');
  FLocalBefore:= KindCount(Db, 'B', 'local_var');
  FEdgesBefore:= TDLEngine.Run(['dump-call-edges', '--db', Db], FWork).StdOut.Trim;
  FCallersBefore:= TDLEngine.Run(['query', 'find-callers', '--name', 'Run', '--resolved', '--json', '--db', Db], FWork).StdOut.Trim;
  FCalleesBefore:= TDLEngine.Run(['find-callees', '--qname', 'receivers.TCaller.ViaLocal', '--json', '--db', Db], FWork).StdOut.Trim;
  FEdgeCountBefore:= 0;
  for var L: string in FEdgesBefore.Replace(#13#10, #10).Split([#10]) do
    if TRegEx.IsMatch(L, '^\d+\|[A-Za-z_][\w.]*\|(certain|ambiguous)$') then
      Inc(FEdgeCountBefore);
  FSizeBefore:= FileSize(Db);
  var P: TDLRunResult:= TDLEngine.Run(['purge-locals', '--db', Db], FWork);
  FPurgeExit:= P.ExitCode;
  FRemoved:= RemovedIn(P.StdOut, 0);
  FParamAfter:= KindCount(Db, 'AAlpha', 'param');
  FLocalAfter:= KindCount(Db, 'B', 'local_var');
  FEdgesAfter:= TDLEngine.Run(['dump-call-edges', '--db', Db], FWork).StdOut.Trim;
  FCallersAfter:= TDLEngine.Run(['query', 'find-callers', '--name', 'Run', '--resolved', '--json', '--db', Db], FWork).StdOut.Trim;
  FCalleesAfter:= TDLEngine.Run(['find-callees', '--qname', 'receivers.TCaller.ViaLocal', '--json', '--db', Db], FWork).StdOut.Trim;
  FSizeAfter:= FileSize(Db);
  var Mutant: string:= TPath.Combine(FWork, 'mutant_2p.sqlite');
  TFile.Copy(Db, Mutant, True);
  var Grow: Int64:= Max(Int64(TWO_PAGES), FSizeBefore + TWO_PAGES - FileSize(Mutant));
  var FS: TFileStream:= TFileStream.Create(Mutant, fmOpenWrite);
  try
    FS.Seek(0, soEnd);
    var Pad: TBytes;
    SetLength(Pad, Grow);
    FS.WriteBuffer(Pad, Length(Pad));
  finally
    FS.Free;
  end;
  FMutantSize:= FileSize(Mutant);
  var P2: TDLRunResult:= TDLEngine.Run(['purge-locals', '--db', Db], FWork);
  FPurge2Exit:= P2.ExitCode;
  FRemoved2:= RemovedIn(P2.StdOut, -1);
  var JDb: string:= TPath.Combine(FWork, 'json_probe.sqlite');
  TCR.Index(Src, JDb, FWork);
  FJsonOut:= TDLEngine.Run(['purge-locals', '--db', JDb, '--json'], FWork).StdOut;
  FJsonRemoved:= -1;
  FJsonHasSizes:= False;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(FJsonOut);
  try
    if V is TJSONObject then
    begin
      FJsonRemoved:= TJSONObject(V).GetValue<Integer>('removed', -1);
      FJsonHasSizes:= (TJSONObject(V).GetValue('size_before') <> nil) and (TJSONObject(V).GetValue('size_after') <> nil);
    end;
  finally
    V.Free;
  end;
end;

procedure TDLCrPurgeLocalsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrPurgeLocalsTest.BeforeParamPresent;
begin
  Assert.IsTrue(FParamBefore = 1, 'count=' + FParamBefore.ToString);
end;

procedure TDLCrPurgeLocalsTest.BeforeLocalPresent;
begin
  Assert.IsTrue(FLocalBefore = 1, 'count=' + FLocalBefore.ToString);
end;

procedure TDLCrPurgeLocalsTest.BeforeEdgesPopulated;
begin
  Assert.IsTrue(FEdgeCountBefore >= 5, 'edges=' + FEdgeCountBefore.ToString);
end;

procedure TDLCrPurgeLocalsTest.PurgeExitsZero;
begin
  Assert.IsTrue(FPurgeExit = 0, 'exit ' + FPurgeExit.ToString);
end;

procedure TDLCrPurgeLocalsTest.PurgeReportedRemoved;
begin
  Assert.IsTrue(FRemoved >= 2, 'removed=' + FRemoved.ToString);
end;

procedure TDLCrPurgeLocalsTest.AfterParamGone;
begin
  Assert.IsTrue(FParamAfter = 0, 'count=' + FParamAfter.ToString);
end;

procedure TDLCrPurgeLocalsTest.AfterLocalGone;
begin
  Assert.IsTrue(FLocalAfter = 0, 'count=' + FLocalAfter.ToString);
end;

procedure TDLCrPurgeLocalsTest.CallEdgesIdentical;
begin
  Assert.IsTrue(FEdgesBefore = FEdgesAfter, 'dump-call-edges changed');
end;

procedure TDLCrPurgeLocalsTest.ResolvedCallersIdentical;
begin
  Assert.IsTrue(FCallersBefore = FCallersAfter, 'find-callers --resolved changed');
end;

procedure TDLCrPurgeLocalsTest.CalleesIdentical;
begin
  Assert.IsTrue(FCalleesBefore = FCalleesAfter, 'find-callees changed');
end;

procedure TDLCrPurgeLocalsTest.SizeWithinOnePage;
begin
  Assert.IsTrue(WithinSlack(FSizeBefore, FSizeAfter), 'before=' + FSizeBefore.ToString + ' after=' + FSizeAfter.ToString);
end;

procedure TDLCrPurgeLocalsTest.MutationFailsSlackCheck;
begin
  Assert.IsFalse(WithinSlack(FSizeBefore, FMutantSize), 'mutant ' + FMutantSize.ToString + ' passed the slack check');
end;

procedure TDLCrPurgeLocalsTest.SecondPurgeExitsZero;
begin
  Assert.IsTrue(FPurge2Exit = 0, 'exit ' + FPurge2Exit.ToString);
end;

procedure TDLCrPurgeLocalsTest.SecondPurgeRemovedNothing;
begin
  Assert.IsTrue(FRemoved2 = 0, 'removed=' + FRemoved2.ToString);
end;

procedure TDLCrPurgeLocalsTest.JsonIsAnObject;
begin
  Assert.IsTrue(FJsonOut.Trim.StartsWith('{'), FJsonOut);
end;

procedure TDLCrPurgeLocalsTest.JsonRemovedAtLeastTwo;
begin
  Assert.IsTrue(FJsonRemoved >= 2, 'removed=' + FJsonRemoved.ToString);
end;

procedure TDLCrPurgeLocalsTest.JsonHasSizeFields;
begin
  Assert.IsTrue(FJsonHasSizes, FJsonOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrPurgeLocalsTest);

end.
