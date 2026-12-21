unit DLT.V210g09.UsesPath;

/// <summary>`call-path --from <unit> --to <unit> --uses` on a 3-unit chain (interface hop, then implementation hop) and an unrelated unit.</summary>
/// <remarks>Fixtures in tests\fixtures\v210g09. Category v210g09.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T4e7.Common;

type
  /// <summary>Uses-path tests.</summary>
  [TestFixture]
  [Category('v210g09')]
  TDLV210G09UsesPathTest = class
  strict private
    FFx: TT4e7Fx;
    function UsesPath(const pFrom, pTo: string; const pExtra: array of string): TC4Res;
  public
    /// <summary>Makes the scratch folder and indexes the four units.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>ChainA to ChainC prints exactly 2 hops, each with its unit file and line, the first marked interface and the second implementation; exit 0.</summary>
    [Test] procedure ChainPrintsTwoHopsWithLines;
    /// <summary>--json gives found true and a hops array of 2 objects carrying from, to, section, file and line.</summary>
    [Test] procedure JsonHasHops;
    /// <summary>No chain (ChainC to ChainA, Lonely to ChainA) is exit 1 with "no path"; positive control: ChainA to ChainB is one hop.</summary>
    [Test] procedure NoPathIsExitOne;
    /// <summary>An unknown unit name is exit 2.</summary>
    [Test] procedure UnknownUnitIsExitTwo;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths;

const
  FIXTURES = 'tests\fixtures\v210g09\src\';
  EXIT_NO_PATH = 1;
  EXIT_BAD = 2;
  TWO_HOPS = 2;
  UNITS: array[0..3] of string = ('ChainA', 'ChainB', 'ChainC', 'Lonely');

procedure TDLV210G09UsesPathTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v210g09');
  for var U in UNITS do
    FFx.Put('src\' + U + '.pas', TFile.ReadAllText(TDLPaths.Repo(FIXTURES + U + '.pas')));
  Assert.AreEqual(0, FFx.Run(['index', FFx.P('src'), '--db', FFx.Db]).Code, 'index of the fixture');
end;

procedure TDLV210G09UsesPathTest.TearDown;
begin
  FFx.Free;
end;

function TDLV210G09UsesPathTest.UsesPath(const pFrom, pTo: string; const pExtra: array of string): TC4Res;
begin
  var Args: TArray<string>:= ['call-path', '--from', pFrom, '--to', pTo, '--uses', '--db', FFx.Db];
  for var A in pExtra do
    Args:= Args + [A];
  Result:= FFx.Run(Args);
end;

procedure TDLV210G09UsesPathTest.ChainPrintsTwoHopsWithLines;
begin
  var R: TC4Res:= UsesPath('ChainA', 'ChainC', []);
  Assert.AreEqual(0, R.Code, R.Out);
  var Hops: Integer:= 0;
  for var L in R.Out.Split([#10]) do
    if L.Contains(' -> ') then Inc(Hops);
  Assert.AreEqual(TWO_HOPS, Hops, R.Out);
  Assert.IsTrue(R.Out.Contains('ChainA -> ChainB') and R.Out.Contains('ChainA.pas:6') and R.Out.Contains('interface'), R.Out);
  Assert.IsTrue(R.Out.Contains('ChainB -> ChainC') and R.Out.Contains('ChainB.pas:10') and R.Out.Contains('implementation'), R.Out);
end;

procedure TDLV210G09UsesPathTest.JsonHasHops;
begin
  var R: TC4Res:= UsesPath('ChainA', 'ChainC', ['--json']);
  Assert.AreEqual(0, R.Code, R.Out);
  var Root: TJSONObject:= R.J as TJSONObject;
  Assert.IsNotNull(Root, R.Out);
  Assert.IsTrue(Root.GetValue('found') is TJSONTrue, R.Out);
  var Hops: TJSONArray:= Root.GetValue('hops') as TJSONArray;
  Assert.IsNotNull(Hops, R.Out);
  Assert.AreEqual(TWO_HOPS, Hops.Count, R.Out);
  var H: TJSONObject:= Hops.Items[1] as TJSONObject;
  Assert.AreEqual('ChainB', H.GetValue<string>('from'));
  Assert.AreEqual('ChainC', H.GetValue<string>('to'));
  Assert.AreEqual('implementation', H.GetValue<string>('section'));
  Assert.AreEqual(10, H.GetValue<Integer>('line'));
  Assert.IsTrue(H.GetValue<string>('file').EndsWith('ChainB.pas'));
end;

procedure TDLV210G09UsesPathTest.NoPathIsExitOne;
begin
  var R: TC4Res:= UsesPath('ChainC', 'ChainA', []);
  Assert.AreEqual(EXIT_NO_PATH, R.Code, R.Out);
  Assert.IsTrue(R.Out.Contains('no path'), R.Out);
  Assert.AreEqual(EXIT_NO_PATH, UsesPath('Lonely', 'ChainA', []).Code, 'an unrelated unit');
  Assert.AreEqual(0, UsesPath('ChainA', 'ChainB', []).Code, 'positive control: one hop');
end;

procedure TDLV210G09UsesPathTest.UnknownUnitIsExitTwo;
begin
  Assert.AreEqual(EXIT_BAD, UsesPath('ChainA', 'NoSuchUnit', []).Code);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210G09UsesPathTest);

end.