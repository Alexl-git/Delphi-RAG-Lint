unit DLT.V169MapReport.Verb;

/// <summary>1.69 MAPREPORT (G-49b): `map-report --map F.map` lists the units a detailed linker map links, biggest first,
/// with bytes (all segments), share and segment count. The fixture is the real map of a small Delphi build
/// (tests\fixtures\sbom\map\SbomApp.map, 15 linked units): System = 5 segments, 64224 bytes (the biggest); SbomApp =
/// .text + .itext, 7788 bytes; SharedUnit = one .text segment, 132 bytes.</summary>
/// <remarks>Category v169mapreport. Needs no index.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Verb-level tests of map-report.</summary>
  [TestFixture]
  [Category('v169mapreport')]
  TDLV169MapReportVerbTest = class
  strict private
    FMap: string;
    FWork: string;
  public
    /// <summary>Locates the fixture map and makes a scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Text: units biggest first, System on the first row with 64224 bytes and 5 segments.</summary>
    [Test] procedure TextListsBiggestFirst;
    /// <summary>Text --top 2: two unit rows and the "13 more" note.</summary>
    [Test] procedure TopCutsTextOnly;
    /// <summary>--json: schema map-report/1, 15 units, never cut by --top; sizes summed over segments.</summary>
    [Test] procedure JsonSumsSegments;
    /// <summary>A map without the detailed section is refused (exit 1) and says how to link one.</summary>
    [Test] procedure NotDetailedMapIsRefused;
    /// <summary>A missing map file exits 1.</summary>
    [Test] procedure MissingMapExitsOne;
    /// <summary>No --map and a bad --top are usage errors (exit 2); an unknown flag is exit 3.</summary>
    [Test] procedure UsageAndUnknownFlag;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  FIXTURE_MAP = 'tests\fixtures\sbom\map\SbomApp.map';
  LINKED_UNITS = 15;
  SYSTEM_BYTES = 64224;
  SYSTEM_SEGMENTS = 5;
  SBOMAPP_BYTES = 7788;
  SHARED_BYTES = 132;

procedure TDLV169MapReportVerbTest.SetupFixture;
begin
  FMap:= TDLPaths.Repo(FIXTURE_MAP);
  FWork:= TDLWorkDir.New('v169-mapreport');
end;

procedure TDLV169MapReportVerbTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV169MapReportVerbTest.TextListsBiggestFirst;
begin
  var R:= TDLEngine.Run(['map-report', '--map', FMap], FWork);
  Assert.AreEqual(0, R.ExitCode, 'exit; stderr: ' + R.StdErr);
  var Lines:= R.OutLines;
  Assert.IsTrue(Length(Lines) >= 5, 'header and rows');  // dl:ok magic-literal@7903 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
  Assert.IsTrue(Lines[1].Contains('units linked: 15'), Lines[1]);
  Assert.IsTrue(Lines[3].Contains(IntToStr(SYSTEM_BYTES)) and Lines[3].EndsWith(' System'), 'first row: ' + Lines[3]);
  Assert.IsTrue(R.StdOut.Contains(IntToStr(SHARED_BYTES)), 'SharedUnit size shown');
end;

procedure TDLV169MapReportVerbTest.TopCutsTextOnly;
begin
  var R:= TDLEngine.Run(['map-report', '--map', FMap, '--top', '2'], FWork);
  Assert.AreEqual(0, R.ExitCode, R.StdErr);
  Assert.AreEqual<Integer>(3 + 2 + 1, Length(R.OutLines), 'three header lines, two units, the "more" note: ' + R.StdOut);  // dl:ok magic-literal@2143 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
  Assert.IsTrue(R.StdOut.Contains('(13 more unit(s)'), R.StdOut);
end;

procedure TDLV169MapReportVerbTest.JsonSumsSegments;
begin
  var R:= TDLEngine.Run(['map-report', '--map', FMap, '--json', '--top', '2'], FWork);
  Assert.AreEqual(0, R.ExitCode, R.StdErr);
  var Root:= TJSONObject.ParseJSONValue(R.StdOut) as TJSONObject;
  Assert.IsNotNull(Root, 'valid JSON: ' + R.StdOut);
  try
    Assert.AreEqual('map-report/1', Root.GetValue<string>('schema'));
    Assert.AreEqual(LINKED_UNITS, Root.GetValue<Integer>('unit_count'));
    var Units:= Root.GetValue<TJSONArray>('units');
    Assert.AreEqual(LINKED_UNITS, Units.Count, '--json is never cut by --top');
    var First:= Units.Items[0] as TJSONObject;
    Assert.AreEqual('System', First.GetValue<string>('unit'));
    Assert.AreEqual(SYSTEM_BYTES, First.GetValue<Integer>('bytes'));
    Assert.AreEqual(SYSTEM_SEGMENTS, First.GetValue<Integer>('segments'));
    var Sum: Int64:= 0;
    for var Item: TJSONValue in Units do
    begin
      var One:= Item as TJSONObject;
      Inc(Sum, One.GetValue<Integer>('bytes'));
      if One.GetValue<string>('unit') = 'SbomApp' then
      begin
        Assert.AreEqual(SBOMAPP_BYTES, One.GetValue<Integer>('bytes'), '.text + .itext');
        Assert.AreEqual(2, One.GetValue<Integer>('segments'));
      end;
      if One.GetValue<string>('unit') = 'SharedUnit' then
        Assert.AreEqual(SHARED_BYTES, One.GetValue<Integer>('bytes'));
    end;
    Assert.AreEqual(Sum, Root.GetValue<Int64>('total_bytes'), 'total = sum of the unit rows');
  finally
    Root.Free;
  end;
end;

procedure TDLV169MapReportVerbTest.NotDetailedMapIsRefused;
begin
  var Plain:= TPath.Combine(FWork, 'plain.map');
  TDLWorkDir.WriteAsciiCrlf(Plain, ' Start         Length     Name                   Class' + #13#10 + ' 0001:00000000 0000B7A4H .text                  CODE');
  var R:= TDLEngine.Run(['map-report', '--map', Plain], FWork);
  Assert.AreEqual(1, R.ExitCode, R.StdErr);
  Assert.AreEqual('', R.StdOut, 'stdout stays empty on an error');
  Assert.IsTrue(R.StdErr.Contains('DCC_MapFile=3'), R.StdErr);
end;

procedure TDLV169MapReportVerbTest.MissingMapExitsOne;
begin
  var R:= TDLEngine.Run(['map-report', '--map', TPath.Combine(FWork, 'nope.map')], FWork);
  Assert.AreEqual(1, R.ExitCode, R.StdErr);
  Assert.IsTrue(R.StdErr.Contains('map file not found'), R.StdErr);
end;

procedure TDLV169MapReportVerbTest.UsageAndUnknownFlag;
begin
  Assert.AreEqual(2, TDLEngine.Run(['map-report'], FWork).ExitCode, 'no --map');
  Assert.AreEqual(2, TDLEngine.Run(['map-report', '--map', FMap, '--top', 'x'], FWork).ExitCode, 'bad --top');
  Assert.AreEqual(3, TDLEngine.Run(['map-report', '--map', FMap, '--bogus'], FWork).ExitCode, 'unknown flag');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169MapReportVerbTest);

end.
