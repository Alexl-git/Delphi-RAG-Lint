unit DLT.D2b4.DocsManifestRoundtrip;

/// <summary>A docs.max_return_cases value in a local .drag-lint.json reaches the document engine, beside an unrelated settings key (run_docs_manifest_roundtrip.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_docs_manifest_roundtrip.ps1 (9 checks -> 9 tests). The cap fixture runs the engine with its own folder as cwd, where the config sits. Category d2b4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.D2b4.Util;

type
  /// <summary>Manifest round trip of the docs cap (twin of run_docs_manifest_roundtrip.ps1).</summary>
  [TestFixture]
  [Category('d2b4')]
  TDLD2b4DocsManifestRoundtripTest = class
  strict private
    FBase: TD4Fx;
    FCap: TD4Fx;
    FBaseTags: TArray<string>;
    FCapTags: TArray<string>;
    FConfigValid: Boolean;
    function ReturnsTags(const pText: string): TArray<string>;
    function First(const pTags: TArray<string>): string;
  public
    /// <summary>Documents the fixture twice, uncapped and capped at 2.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folders.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>baseline: exactly one returns tag.</summary>
    [Test] procedure BaselineOneTag;
    /// <summary>baseline (uncapped): all 3 cases observed.</summary>
    [Test] procedure BaselineAllCases;
    /// <summary>fixture .drag-lint.json is valid JSON.</summary>
    [Test] procedure ConfigValid;
    /// <summary>cap=2: exactly one returns tag.</summary>
    [Test] procedure CapOneTag;
    /// <summary>cap=2: Observed: present.</summary>
    [Test] procedure CapObserved;
    /// <summary>cap=2: keeps first two cases.</summary>
    [Test] procedure CapKeepsFirstTwo;
    /// <summary>cap=2: drops the third case.</summary>
    [Test] procedure CapDropsThird;
    /// <summary>cap=2 returns DIFFERS from the uncapped baseline.</summary>
    [Test] procedure CapDiffersFromBaseline;
    /// <summary>the unrelated settings key did not prevent docs.max_return_cases from being read.</summary>
    [Test] procedure UnrelatedKeyHarmless;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.WorkDir,
  DLT.Doc1.Util;

function Fixture: TArray<string>;
begin
  Result:= ['unit uRoundtrip;', 'interface', 'function Grab(const AWidth: Integer): Boolean;', 'implementation',
    'function Grab(const AWidth: Integer): Boolean;', 'var rlines: Integer;', 'begin', '  Result := True;',
    '  Result := False;', '  rlines := AWidth;', '  Result := rlines <> 0;', 'end;', 'end.'];
end;

function TDLD2b4DocsManifestRoundtripTest.ReturnsTags(const pText: string): TArray<string>;
begin
  Result:= nil;
  for var M: TMatch in TRegEx.Matches(pText, '<returns>.*?</returns>') do
    Result:= Result + [M.Value];
end;

function TDLD2b4DocsManifestRoundtripTest.First(const pTags: TArray<string>): string;
begin
  Result:= (if Length(pTags) > 0 then pTags[0] else '');
end;

procedure TDLD2b4DocsManifestRoundtripTest.SetupFixture;
begin
  var Ec: Integer;
  FBase:= TD4.Stage('rtbase', 'uRoundtrip', Fixture, 'baseline');
  TD4.Doc(FBase, ['--qname', 'uRoundtrip.Grab', '--apply', '--no-backup'], Ec);
  FBaseTags:= ReturnsTags(TD1.Get(FBase.Pas));

  FCap:= TD4.NewFx('rtcap');
  FCap.Dir:= FCap.Work + '\cap';
  TDirectory.CreateDirectory(FCap.Dir);
  FCap.Pas:= FCap.Dir + '\uRoundtrip.pas';
  FCap.Db:= FCap.Work + '\cap.sqlite';
  TD4.AddUnit(FCap, 'uRoundtrip', Fixture);
  var Cfg: string:= '{ "settings": { "sizeGuardMB": 1500 }, "docs": { "max_return_cases": 2 } }';
  TD1.Put(FCap.Dir + '\.drag-lint.json', Cfg + #10);
  var V: TJSONValue:= TJSONObject.ParseJSONValue(Cfg);
  FConfigValid:= V <> nil;
  V.Free;
  TD4.Reindex(FCap);
  TD4.Doc(FCap, ['--qname', 'uRoundtrip.Grab', '--apply', '--no-backup'], Ec);
  FCapTags:= ReturnsTags(TD1.Get(FCap.Pas));
end;

procedure TDLD2b4DocsManifestRoundtripTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FBase.Work);
  TDLWorkDir.Drop(FCap.Work);
end;

procedure TDLD2b4DocsManifestRoundtripTest.BaselineOneTag;
begin
  Assert.AreEqual(1, Integer(Length(FBaseTags)), 'returns tag count');
end;

procedure TDLD2b4DocsManifestRoundtripTest.BaselineAllCases;
begin
  var T: string:= First(FBaseTags);
  Assert.IsTrue(TD1.M(T, 'True') and TD1.M(T, 'False') and TD1.M(T, 'rlines'), T);
end;

procedure TDLD2b4DocsManifestRoundtripTest.ConfigValid;
begin
  Assert.IsTrue(FConfigValid, 'invalid JSON');
end;

procedure TDLD2b4DocsManifestRoundtripTest.CapOneTag;
begin
  Assert.AreEqual(1, Integer(Length(FCapTags)), 'returns tag count');
end;

procedure TDLD2b4DocsManifestRoundtripTest.CapObserved;
begin
  Assert.IsTrue(TD1.M(First(FCapTags), 'Observed:'), First(FCapTags));
end;

procedure TDLD2b4DocsManifestRoundtripTest.CapKeepsFirstTwo;
begin
  var T: string:= First(FCapTags);
  Assert.IsTrue(TD1.M(T, 'True') and TD1.M(T, 'False'), T);
end;

procedure TDLD2b4DocsManifestRoundtripTest.CapDropsThird;
begin
  Assert.IsTrue((Length(FCapTags) > 0) and not TD1.M(First(FCapTags), 'rlines'), First(FCapTags));
end;

procedure TDLD2b4DocsManifestRoundtripTest.CapDiffersFromBaseline;
begin
  Assert.IsTrue((Length(FCapTags) > 0) and (Length(FBaseTags) > 0) and (First(FCapTags) <> First(FBaseTags)),
    'cap=' + First(FCapTags) + ' baseline=' + First(FBaseTags));
end;

procedure TDLD2b4DocsManifestRoundtripTest.UnrelatedKeyHarmless;
begin
  Assert.IsTrue((Length(FCapTags) > 0) and not TD1.M(First(FCapTags), 'rlines'), First(FCapTags));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b4DocsManifestRoundtripTest);

end.
