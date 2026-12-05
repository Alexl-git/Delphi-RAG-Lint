unit DLT.T2f1.IndexFingerprintEntryPoints;

/// <summary>The two index entry points agree about one database's fingerprint: after `index --all --only Section` an ad-hoc
/// `index &lt;dir&gt; --db &lt;same db&gt;` announces no "Indexer changed", skips every file as up-to-date and re-parses nothing; the manifest run
/// after the ad-hoc one re-parses nothing either; `--no-preprocess` ad-hoc still announces the change (positive control).</summary>
/// <remarks>Twin of tests\autotest\run_index_fingerprint_entry_points.ps1 (9 checks -> 9 tests, same expectations). The runs happen
/// once, in the fixture set-up; category t2f1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_fingerprint_entry_points.ps1 twin.</summary>
  [TestFixture]
  [Category('t2f1')]
  TDLT2f1IndexFingerprintEntryPointsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure F1FingerprintEntryCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T2f1.Common;

const
  CHANGED = 'Indexer changed since this DB was built';
  EXPECTED_FILES = 3;

procedure TDLT2f1IndexFingerprintEntryPointsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2f1fpentry');
  try
    for var U: string in ['alpha', 'beta', 'gamma'] do
      Fx.Put('src\' + U + '.pas', 'unit ' + U + ';'#10'interface'#10'procedure ' + U + 'Proc;'#10'implementation'#10'procedure ' + U + 'Proc; begin end;'#10'end.'#10);
    Fx.Put('manifest.drag-lint.json', '{'#10'  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },'#10 +
      '  "indexes": {'#10'    "outDir": "out",'#10'    "sections": ['#10'      { "name": "FpEntrySection", "db": "fpentry.sqlite", "include": ["src"] }'#10'    ]'#10'  }'#10'}'#10);
    var Db: string:= Fx.P('out\fpentry.sqlite');
    var R1: string:= TT2f.Eng(Fx, ['index', '--all', '--config', Fx.P('manifest.drag-lint.json'), '--only', 'FpEntrySection', '--jobs', '1']).Both;
    FRec.Add('SANITY1', C4Rx(R1, 'alpha\.pas'), R1);
    FRec.Add('SANITY2', TFile.Exists(Db), Db);
    var R2: string:= TT2f.Eng(Fx, ['index', Fx.P('src'), '--db', Db]).Both;
    FRec.Add('2a', not R2.Contains(CHANGED), TT2f.Lines(R2, 'Indexer changed'));
    FRec.Add('2b', TT2f.UpToDate(R2) = EXPECTED_FILES, Format('skipped=%d expected=%d', [TT2f.UpToDate(R2), EXPECTED_FILES]));
    FRec.Add('2c', TT2f.Parsed(R2) = 0, Format('files re-parsed=%d (expected 0 of %d)', [TT2f.Parsed(R2), EXPECTED_FILES]));
    var R3: string:= TT2f.Eng(Fx, ['index', '--all', '--config', Fx.P('manifest.drag-lint.json'), '--only', 'FpEntrySection', '--jobs', '1']).Both;
    FRec.Add('3a', not R3.Contains(CHANGED), TT2f.Lines(R3, 'Indexer changed'));
    FRec.Add('3b', TT2f.Parsed(R3) = 0, Format('files re-parsed=%d (expected 0 of %d)', [TT2f.Parsed(R3), EXPECTED_FILES]));
    var R4: string:= TT2f.Eng(Fx, ['index', Fx.P('src'), '--db', Db, '--no-preprocess']).Both;
    FRec.Add('4', R4.Contains(CHANGED), R4);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2f1IndexFingerprintEntryPointsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2f1IndexFingerprintEntryPointsTest.F1FingerprintEntryCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('F1FingerprintEntryCheck', ['SANITY1', 'SANITY2', '2a', '2b', '2c', '3a', '3b', '4']);
  TDUnitX.RegisterTestFixture(TDLT2f1IndexFingerprintEntryPointsTest);

end.
