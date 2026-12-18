unit DLT.V170cfg2.Tests;

/// <summary>1.70.1 lane CFG2: (1) TManifestIO.ToJson / Save keep the isolation keys
/// <c>isolated</c>, <c>settings.ignoreLocalConfig</c> and <c>settings.studio</c> through a
/// load -> save -> load round trip; (2) a library section of `index --all` takes its default
/// Studio from the same chain as a project (settings.studio, else BDS 37.0 when registered,
/// else the newest installed), not the fixed BDS 37.0.</summary>
/// <remarks>New test (no PowerShell runner). Category v170cfg2. Part 2 runs a private engine copy
/// with `index --all --dry-run --json` against a BDS registry fixture (DRAGLINT_TEST_BDS_REGISTRY);
/// no real config or DB is read or written. Part 2 has a positive control: a manifest pinning the
/// section to 37.0 keeps the D13 label.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Round trip of the isolation keys and the library default Studio.</summary>
  [TestFixture]
  [Category('v170cfg2')]
  TDLV170Cfg2Test = class
  strict private
    FDefaultPlan: string;
    FStudioPlan: string;
    FPinnedPlan: string;
  public
    /// <summary>Runs the engine children once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Load -> Save -> Load keeps isolated, ignoreLocalConfig and studio.</summary>
    [Test] procedure RoundTripKeepsIsolationKeys;
    /// <summary>A manifest without the keys writes none of them (a save pins no default).</summary>
    [Test] procedure SaveWritesNoKeyThatWasNotSet;
    /// <summary>No studio named, BDS 37.0 not installed: the library section is the D12 one.</summary>
    [Test] procedure LibrarySectionDefaultIsNewestInstalled;
    /// <summary>settings.studio in the engine's manifest is the library section's default.</summary>
    [Test] procedure LibrarySectionDefaultIsConfiguredStudio;
    /// <summary>Positive control: a section pinned to 37.0 keeps the D13 label.</summary>
    [Test] procedure ControlPinnedSectionKeepsItsStudio;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir,
  System.JSON,
  Winapi.Windows,
  DRagLint.Index.Manifest,
  DLT.T2c4.Common,
  DLT.T4e4.Common;

const
  REG_ENV = 'DRAGLINT_TEST_BDS_REGISTRY';
  LIB_SECTION = '"sections": [ { "name": "Lib", "source": "registry-libraries", "platforms": ["Win64"], ' +
    '"db": "lib-{platform}-{compiler}.sqlite" } ]';
  PINNED_SECTION = '"sections": [ { "name": "Lib", "source": "registry-libraries", "platforms": ["Win64"], ' +
    '"studio": "37.0", "db": "lib-{platform}-{compiler}.sqlite" } ]';

{ Runs `index --all --dry-run --json` of pExe with the registry fixture set for this one child. }
function DryPlan(const pExe, pCwd, pReg: string): string;
var
  Saved: string;
begin
  Saved:= GetEnvironmentVariable(REG_ENV);
  SetEnvironmentVariable(PChar(REG_ENV), PChar(pReg));
  try
    Result:= TT4.OutOf(pExe, pCwd, ['index', '--all', '--dry-run', '--json']);
  finally
    if Saved = '' then SetEnvironmentVariable(PChar(REG_ENV), nil)
    else SetEnvironmentVariable(PChar(REG_ENV), PChar(Saved));
  end;
end;

{ Load (ParseText) -> Save to a scratch file -> read the file back -> ParseText. }
function RoundTrip(const pJson: string; out pSaved: string): TIndexManifest;
var
  First: TIndexManifest;
  Path: string;
begin
  First:= TManifestIO.ParseText(pJson, TPath.GetTempPath);  // dl-hyg:ok base dir argument only, nothing is written there
  Path:= TPath.Combine(TDLWorkDir.New('cfg2'), 'dl-cfg2-' + TGUID.NewGuid.ToString + '.json');
  try
    TManifestIO.Save(First, Path);
    pSaved:= TFile.ReadAllText(Path);
    Result:= TManifestIO.ParseText(pSaved, TPath.GetTempPath);  // dl-hyg:ok base dir argument only, nothing is written there
  finally
    TFile.Delete(Path);
  end;
end;

procedure TDLV170Cfg2Test.SetupFixture;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v170cfg2');
  try
    TDirectory.CreateDirectory(Fx.P('bds22'));
    TDirectory.CreateDirectory(Fx.P('bds23'));
    Fx.Put('reg.json', '{ "22.0": { "RootDir": "' + Fx.P('bds22').Replace('\', '\\') + '" }, ' +
      '"23.0": { "RootDir": "' + Fx.P('bds23').Replace('\', '\\') + '" } }');
    var Cwd: string:= Fx.P('work');
    TDirectory.CreateDirectory(Cwd);
    var Def: string:= TT4.PrivateEngine(Fx, 'def');
    Fx.Put('def\drag-lint.json', '{ "isolated": true, "settings": { "maxJobs": 1 }, "indexes": { ' + LIB_SECTION + ' } }');
    var Stu: string:= TT4.PrivateEngine(Fx, 'stu');
    Fx.Put('stu\drag-lint.json', '{ "isolated": true, "settings": { "maxJobs": 1, "studio": "22.0" }, "indexes": { ' +
      LIB_SECTION + ' } }');
    var Pin: string:= TT4.PrivateEngine(Fx, 'pin');
    Fx.Put('pin\drag-lint.json', '{ "isolated": true, "settings": { "maxJobs": 1 }, "indexes": { ' + PINNED_SECTION + ' } }');
    FDefaultPlan:= DryPlan(Def, Cwd, Fx.P('reg.json'));
    FStudioPlan := DryPlan(Stu, Cwd, Fx.P('reg.json'));
    FPinnedPlan := DryPlan(Pin, Cwd, Fx.P('reg.json'));
  finally
    Fx.Free;
  end;
end;

procedure TDLV170Cfg2Test.RoundTripKeepsIsolationKeys;
var
  Saved: string;
begin
  var M: TIndexManifest:= RoundTrip('{ "isolated": true, "settings": { "ignoreLocalConfig": true, ' +
    '"studio": "37.0", "maxJobs": 3 }, "indexes": { "sections": [] } }', Saved);
  Assert.IsTrue(M.Isolated, 'isolated lost: ' + Saved);
  Assert.IsTrue(M.Settings.IgnoreLocalConfig, 'settings.ignoreLocalConfig lost: ' + Saved);
  Assert.AreEqual('37.0', M.Settings.Studio, 'settings.studio lost: ' + Saved);
  Assert.AreEqual(3, M.Settings.MaxJobs, 'control: maxJobs kept: ' + Saved);
end;

procedure TDLV170Cfg2Test.SaveWritesNoKeyThatWasNotSet;
var
  Saved: string;
begin
  var M: TIndexManifest:= RoundTrip('{ "settings": { "maxJobs": 3 }, "indexes": { "sections": [] } }', Saved);
  Assert.IsFalse(M.Isolated);
  Assert.IsFalse(M.Settings.IgnoreLocalConfig);
  Assert.AreEqual('', M.Settings.Studio);
  Assert.IsFalse(Saved.Contains('isolated') or Saved.Contains('ignoreLocalConfig') or Saved.Contains('"studio"'), Saved);
end;

procedure TDLV170Cfg2Test.LibrarySectionDefaultIsNewestInstalled;
begin
  Assert.IsTrue(FDefaultPlan.Contains('-D12.sqlite'), FDefaultPlan);
  Assert.IsFalse(FDefaultPlan.Contains('-D13.sqlite'), FDefaultPlan);
end;

procedure TDLV170Cfg2Test.LibrarySectionDefaultIsConfiguredStudio;
begin
  Assert.IsTrue(FStudioPlan.Contains('-D11.sqlite'), FStudioPlan);
end;

procedure TDLV170Cfg2Test.ControlPinnedSectionKeepsItsStudio;
begin
  Assert.IsTrue(FPinnedPlan.Contains('-D13.sqlite'), FPinnedPlan);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170Cfg2Test);

end.