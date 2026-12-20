unit DLT.D2b1.DepsReport;

/// <summary>`deps-report`: project-vs-external classification, grouping, shortest path, D5 attribution
/// (an external unit is credited only to the units that name it, each edge once) and the
/// json | csv output formats, including byte-identical determinism across two runs.</summary>
/// <remarks>Twin of tests\autotest\run_deps_report.ps1 (31 checks -> 31 tests, same expectations; the
/// fixture texts are areas\d2b1\fixtures\proj*.txt and libunit.pas.txt, the last placed under a
/// folder literally named dcc so IsLibraryPath fires). Category d2b1.</remarks>

interface

uses
  DUnitX.TestFramework,
  System.JSON;

type
  /// <summary>run_deps_report.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@462b -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('d2b1')]
  TDLD2bDepsReportTest = class
  strict private
    FWork: string;
    FIndexCode: Integer;
    FJson1: string;
    FJson2: string;
    FRep: TJSONObject;
    FEdgesRep: TJSONObject;
    FCsv: TArray<string>;
    function Rep: TJSONObject;
    function EdgesRep: TJSONObject;
    function Ext(const pUnit: string): TJSONObject;
    function Str(pObj: TJSONObject; const pName: string): string;
    function Joined(pObj: TJSONObject; const pName: string): string;
    function IsTrue(pObj: TJSONObject; const pName: string): Boolean;
    function Int(pObj: TJSONObject; const pName: string): Integer;
    function EdgeSources(const pExternal: string): string;
    function CountOfExternals: Integer;
  public
    /// <summary>Builds and indexes the fixture and runs every deps-report call once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder and parsed JSON.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>deps-report json parses as JSON.</summary>
    [Test] procedure JsonParses;
    /// <summary>NotIndexedLib is in externals.</summary>
    [Test] procedure NilInExternals;
    /// <summary>NotIndexedLib resolved=false.</summary>
    [Test] procedure NilUnresolved;
    /// <summary>NotIndexedLib group=unknown.</summary>
    [Test] procedure NilGroupUnknown;
    /// <summary>NotIndexedLib used_by_count at least 1.</summary>
    [Test] procedure NilUsedByCount;
    /// <summary>projmain is in NotIndexedLib used_by.</summary>
    [Test] procedure NilUsedByProjmain;
    /// <summary>NotIndexedLib shortest_path is bare projmain>NotIndexedLib.</summary>
    [Test] procedure NilShortestPath;
    /// <summary>LibUnit is in externals.</summary>
    [Test] procedure LibInExternals;
    /// <summary>LibUnit resolved=true (indexed, but under dcc).</summary>
    [Test] procedure LibResolved;
    /// <summary>LibUnit used_by_count at least 1.</summary>
    [Test] procedure LibUsedByCount;
    /// <summary>LibUnit group=RTL (the dcc path trigger doubles as RTL classifier).</summary>
    [Test] procedure LibGroupRtl;
    /// <summary>System.SysUtils is in externals.</summary>
    [Test] procedure SysUtilsInExternals;
    /// <summary>System.SysUtils group=RTL.</summary>
    [Test] procedure SysUtilsGroupRtl;
    /// <summary>ProjHelper is NOT in externals (resolved, non-library project unit).</summary>
    [Test] procedure ProjHelperNotExternal;
    /// <summary>TransOnlyLib is in externals.</summary>
    [Test] procedure TolInExternals;
    /// <summary>TransOnlyLib used_by is exactly [projmid, projmid2] (not the program).</summary>
    [Test] procedure TolUsedByExact;
    /// <summary>TransOnlyLib used_by_count = 2.</summary>
    [Test] procedure TolUsedByCount;
    /// <summary>TransOnlyLib sections = [implementation].</summary>
    [Test] procedure TolSections;
    /// <summary>summary.external_unit_count equals the externals length.</summary>
    [Test] procedure SummaryCountMatches;
    /// <summary>summary.external_unit_count at least 3.</summary>
    [Test] procedure SummaryCountAtLeastThree;
    /// <summary>summary.unresolved_count at least 1 (NotIndexedLib).</summary>
    [Test] procedure SummaryUnresolved;
    /// <summary>deps-report --edges json parses as JSON.</summary>
    [Test] procedure EdgesJsonParses;
    /// <summary>edges contains projmain -> NotIndexedLib.</summary>
    [Test] procedure EdgesHasProjmainNil;
    /// <summary>edges for TransOnlyLib are exactly [projmid, projmid2].</summary>
    [Test] procedure EdgesTolExact;
    /// <summary>edges are distinct (source, external) pairs.</summary>
    [Test] procedure EdgesDistinct;
    /// <summary>summary.external_edge_count equals the edges length.</summary>
    [Test] procedure EdgesSummaryMatches;
    /// <summary>csv header line present.</summary>
    [Test] procedure CsvHeader;
    /// <summary>csv has at least one data row.</summary>
    [Test] procedure CsvHasRows;
    /// <summary>csv has a data row for NotIndexedLib.</summary>
    [Test] procedure CsvHasNil;
    /// <summary>Two --format json runs are byte-identical.</summary>
    [Test] procedure JsonDeterministic;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.D2b1.Common,
  DLT.Engine,
  DLT.FX,
  DLT.WorkDir;

function JsonStart(const pText, pOpen: string): string;
begin
  var B: Integer:= pText.IndexOf(pOpen);
  Result:= if B < 0 then '' else pText.Substring(B);
end;

function TDLD2bDepsReportTest.Ext(const pUnit: string): TJSONObject;
begin
  Result:= nil;
  if FRep = nil then
    Exit;
  var Arr: TJSONArray:= FRep.GetValue('externals') as TJSONArray;
  if Arr <> nil then
    for var V: TJSONValue in Arr do
      if (V is TJSONObject) and (TJSONObject(V).GetValue('unit') <> nil) and (TJSONObject(V).GetValue('unit').Value = pUnit) then
        Exit(TJSONObject(V));
end;

function TDLD2bDepsReportTest.Str(pObj: TJSONObject; const pName: string): string;
begin
  Result:= '';
  if (pObj <> nil) and (pObj.GetValue(pName) <> nil) then
    Result:= pObj.GetValue(pName).Value;
end;

function TDLD2bDepsReportTest.Joined(pObj: TJSONObject; const pName: string): string;
begin
  Result:= '';
  if pObj = nil then
    Exit;
  var Arr: TJSONArray:= pObj.GetValue(pName) as TJSONArray;
  if Arr <> nil then
    for var V: TJSONValue in Arr do
      Result:= Result + (if Result = '' then '' else ',') + V.Value;
end;

function TDLD2bDepsReportTest.IsTrue(pObj: TJSONObject; const pName: string): Boolean;
begin
  Result:= (pObj <> nil) and (pObj.GetValue(pName) is TJSONTrue);
end;

function TDLD2bDepsReportTest.Int(pObj: TJSONObject; const pName: string): Integer;
begin
  Result:= StrToIntDef(Str(pObj, pName), -1);
end;

function TDLD2bDepsReportTest.CountOfExternals: Integer;
begin
  Result:= 0;
  if FRep <> nil then
  begin
    var Arr: TJSONArray:= FRep.GetValue('externals') as TJSONArray;
    if Arr <> nil then
      Result:= Arr.Count;
  end;
end;

function TDLD2bDepsReportTest.EdgeSources(const pExternal: string): string;
begin
  Result:= '';
  if FEdgesRep = nil then
    Exit;
  var Names: TList<string>:= TList<string>.Create;
  try
    var Arr: TJSONArray:= FEdgesRep.GetValue('edges') as TJSONArray;
    if Arr <> nil then
      for var V: TJSONValue in Arr do
        if (V is TJSONObject) and (Str(TJSONObject(V), 'external_unit') = pExternal) then
          Names.Add(Str(TJSONObject(V), 'source_unit'));
    Names.Sort;
    Result:= string.Join(',', Names.ToArray);
  finally
    Names.Free;
  end;
end;

procedure TDLD2bDepsReportTest.SetupFixture;
begin
  var Src: string;
  FWork:= TD2b.Stage('depsreport', ['projmain.pas.txt', 'projhelper.pas.txt', 'projprog.dpr.txt', 'projmid.pas.txt',
    'libunit.pas.txt'], Src);
  var Dcc: string:= TPath.Combine(Src, 'dcc');
  TDirectory.CreateDirectory(Dcc);
  TFile.Move(TPath.Combine(Src, 'libunit.pas'), TPath.Combine(Dcc, 'libunit.pas'));
  var Mid: string:= TFile.ReadAllText(TPath.Combine(Src, 'projmid.pas'), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Src, 'projmid2.pas'), Mid.Replace('unit projmid;', 'unit projmid2;'), TEncoding.ASCII);
  var Db: string:= TPath.Combine(FWork, 'deps.sqlite');
  FIndexCode:= TFX.Index(Src, Db, FWork).ExitCode;
  FJson1:= TDLEngine.Run(['deps-report', '--db', Db, '--format', 'json'], FWork).StdOut;
  FRep:= TJSONObject.ParseJSONValue(JsonStart(FJson1, '{')) as TJSONObject;
  FEdgesRep:= TJSONObject.ParseJSONValue(JsonStart(TDLEngine.Run(['deps-report', '--db', Db, '--edges', '--format', 'json'],
    FWork).StdOut, '{')) as TJSONObject;
  for var L: string in TDLEngine.Run(['deps-report', '--db', Db, '--format', 'csv'], FWork).StdOut.Split([#10]) do
    FCsv:= FCsv + [L.TrimRight([#13])];
  FJson2:= TDLEngine.Run(['deps-report', '--db', Db, '--format', 'json'], FWork).StdOut;
end;

procedure TDLD2bDepsReportTest.TearDownFixture;
begin
  FRep.Free;
  FEdgesRep.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2bDepsReportTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexCode, 'index exit code');
end;

procedure TDLD2bDepsReportTest.JsonParses;
begin
  Assert.IsNotNull(FRep, 'deps-report json did not parse: ' + FJson1);
end;

procedure TDLD2bDepsReportTest.NilInExternals;
begin
  Assert.IsNotNull(Ext('NotIndexedLib'), 'NotIndexedLib in externals');
end;

procedure TDLD2bDepsReportTest.NilUnresolved;
begin
  Assert.IsNotNull(Ext('NotIndexedLib'), 'NotIndexedLib in externals');
  Assert.IsFalse(IsTrue(Ext('NotIndexedLib'), 'resolved'), 'resolved');
end;

procedure TDLD2bDepsReportTest.NilGroupUnknown;
begin
  Assert.AreEqual('unknown', Str(Ext('NotIndexedLib'), 'group'), 'group');
end;

procedure TDLD2bDepsReportTest.NilUsedByCount;
begin
  Assert.IsTrue(Int(Ext('NotIndexedLib'), 'used_by_count') >= 1, 'used_by_count');
end;

procedure TDLD2bDepsReportTest.NilUsedByProjmain;
begin
  Assert.IsTrue((',' + Joined(Ext('NotIndexedLib'), 'used_by') + ',').Contains(',projmain,'), 'used_by: ' + Joined(Ext('NotIndexedLib'), 'used_by'));
end;

procedure TDLD2bDepsReportTest.NilShortestPath;
begin
  Assert.AreEqual('projmain>NotIndexedLib', Str(Ext('NotIndexedLib'), 'shortest_path'), 'shortest_path');
end;

procedure TDLD2bDepsReportTest.LibInExternals;
begin
  Assert.IsNotNull(Ext('LibUnit'), 'LibUnit in externals');
end;

procedure TDLD2bDepsReportTest.LibResolved;
begin
  Assert.IsNotNull(Ext('LibUnit'), 'LibUnit in externals');
  Assert.IsTrue(IsTrue(Ext('LibUnit'), 'resolved'), 'resolved');
end;

procedure TDLD2bDepsReportTest.LibUsedByCount;
begin
  Assert.IsTrue(Int(Ext('LibUnit'), 'used_by_count') >= 1, 'used_by_count');
end;

procedure TDLD2bDepsReportTest.LibGroupRtl;
begin
  Assert.AreEqual('RTL', Str(Ext('LibUnit'), 'group'), 'group');
end;

procedure TDLD2bDepsReportTest.SysUtilsInExternals;
begin
  Assert.IsNotNull(Ext('System.SysUtils'), 'System.SysUtils in externals');
end;

procedure TDLD2bDepsReportTest.SysUtilsGroupRtl;
begin
  Assert.AreEqual('RTL', Str(Ext('System.SysUtils'), 'group'), 'group');
end;

procedure TDLD2bDepsReportTest.ProjHelperNotExternal;
begin
  Assert.IsNotNull(FRep, 'report parsed');
  Assert.IsNull(Ext('ProjHelper'), 'ProjHelper is a project unit and must not be external');
end;

procedure TDLD2bDepsReportTest.TolInExternals;
begin
  Assert.IsNotNull(Ext('TransOnlyLib'), 'TransOnlyLib in externals');
end;

procedure TDLD2bDepsReportTest.TolUsedByExact;
begin
  Assert.AreEqual('projmid,projmid2', Joined(Ext('TransOnlyLib'), 'used_by'), 'used_by');
end;

procedure TDLD2bDepsReportTest.TolUsedByCount;
begin
  Assert.AreEqual(2, Int(Ext('TransOnlyLib'), 'used_by_count'), 'used_by_count');
end;

procedure TDLD2bDepsReportTest.TolSections;
begin
  Assert.AreEqual('implementation', Joined(Ext('TransOnlyLib'), 'sections'), 'sections');
end;

function TDLD2bDepsReportTest.Rep: TJSONObject;
begin
  Assert.IsNotNull(FRep, 'deps-report --format json printed no JSON object');
  Result:= FRep;
end;

function TDLD2bDepsReportTest.EdgesRep: TJSONObject;
begin
  Assert.IsNotNull(FEdgesRep, 'deps-report --edges --format json printed no JSON object');
  Result:= FEdgesRep;
end;

procedure TDLD2bDepsReportTest.SummaryCountMatches;
begin
  Assert.AreEqual(CountOfExternals, Int(Rep.GetValue('summary') as TJSONObject, 'external_unit_count'), 'external_unit_count');
end;

procedure TDLD2bDepsReportTest.SummaryCountAtLeastThree;
begin
  Assert.IsTrue(Int(Rep.GetValue('summary') as TJSONObject, 'external_unit_count') >= 3, 'external_unit_count');  // dl:ok magic-literal@65f0 -- REVIEWED 2026-12-03 DTEST2b: the expected value of the twinned runner check
end;

procedure TDLD2bDepsReportTest.SummaryUnresolved;
begin
  Assert.IsTrue(Int(Rep.GetValue('summary') as TJSONObject, 'unresolved_count') >= 1, 'unresolved_count');
end;

procedure TDLD2bDepsReportTest.EdgesJsonParses;
begin
  Assert.IsNotNull(FEdgesRep, 'deps-report --edges json did not parse');
end;

procedure TDLD2bDepsReportTest.EdgesHasProjmainNil;
begin
  Assert.IsTrue((',' + EdgeSources('NotIndexedLib') + ',').Contains(',projmain,'),
    'sources of NotIndexedLib: ' + EdgeSources('NotIndexedLib'));
end;

procedure TDLD2bDepsReportTest.EdgesTolExact;
begin
  Assert.AreEqual('projmid,projmid2', EdgeSources('TransOnlyLib'), 'sources of TransOnlyLib');
end;

procedure TDLD2bDepsReportTest.EdgesDistinct;
begin
  var Seen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    var Dups: string:= '';
    var Arr: TJSONArray:= EdgesRep.GetValue('edges') as TJSONArray;
    Assert.IsNotNull(Arr, 'no edges array');
    for var V: TJSONValue in Arr do
    begin
      var Key: string:= (Str(TJSONObject(V), 'source_unit') + '|' + Str(TJSONObject(V), 'external_unit')).ToLowerInvariant;
      if Seen.ContainsKey(Key) then
        Dups:= Dups + Key + ' '
      else
        Seen.Add(Key, True);
    end;
    Assert.AreEqual('', Dups, 'duplicate edges');
  finally
    Seen.Free;
  end;
end;

procedure TDLD2bDepsReportTest.EdgesSummaryMatches;
begin
  var Arr: TJSONArray:= EdgesRep.GetValue('edges') as TJSONArray;
  Assert.IsNotNull(Arr, 'no edges array');
  Assert.AreEqual(Arr.Count, Int(EdgesRep.GetValue('summary') as TJSONObject, 'external_edge_count'), 'external_edge_count');
end;

procedure TDLD2bDepsReportTest.CsvHeader;
begin
  Assert.IsTrue(Length(FCsv) > 0, 'csv has lines');
  Assert.AreEqual('unit,group,resolved,used_by_count,shortest_path', FCsv[0], 'csv header');
end;

procedure TDLD2bDepsReportTest.CsvHasRows;
begin
  var N: Integer:= 0;
  for var I: Integer:= 1 to High(FCsv) do
    if FCsv[I].Trim <> '' then
      Inc(N);
  Assert.IsTrue(N >= 1, 'csv data rows');
end;

procedure TDLD2bDepsReportTest.CsvHasNil;
begin
  var N: Integer:= 0;
  for var I: Integer:= 1 to High(FCsv) do
    if FCsv[I].StartsWith('NotIndexedLib,') then
      Inc(N);
  Assert.IsTrue(N > 0, 'csv row for NotIndexedLib');
end;

procedure TDLD2bDepsReportTest.JsonDeterministic;
begin
  Assert.IsTrue(FJson1 = FJson2, Format('two json runs differ (len %d / %d)', [FJson1.Length, FJson2.Length]));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2bDepsReportTest);

end.
