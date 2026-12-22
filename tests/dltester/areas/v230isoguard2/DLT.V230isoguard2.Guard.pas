unit DLT.V230isoguard2.Guard;

/// <summary>2.3 lane ISOGUARD2. A stray engine copy (neither third_party\dll-win32|64, an installed
/// engine nor isolated) REFUSES (exit 2, nothing written) every verb that would write a db a
/// .drag-lint.json "db" key chose: purge-locals, fb-snapshot, refresh-findings, reconcile-project,
/// compile-check, test-store-freshness; proptree answers read-only (no write-back) with a NOTE.
/// The installed-layout exemption needs an exe folder under an install root (Program Files,
/// %LOCALAPPDATA%) and not under %LOCALAPPDATA%\Temp; a real %APPDATA% manifest alone exempts nothing.</summary>
/// <remarks>New test (no PowerShell runner). Category v230isoguard2. Every child is a private engine
/// copy in a scratch folder with scratch config files; the machine-wide C:\Projects\.drag-lint.json is
/// never read (cwd is scratch, DRAGLINT_NO_USER_DEFAULTS cleared, the walk stops at the first scratch
/// file) and never written. Every refusal has a positive control: installed layout and explicit --db.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework;

type
  /// <summary>Stray-engine write guard on every config-db writing verb.</summary>
  [TestFixture]
  [Category('v230isoguard2')]
  TDLV230IsoGuard2Test = class
  strict private
    FStray: TDictionary<string, string>;
    FInstalled: TDictionary<string, string>;
    FExplicit: TDictionary<string, string>;
    FTempOut: string;
    FTempIndexed: Boolean;
    FAppDataOut: string;
    FAppDataIndexed: Boolean;
    FInstIndexed: Boolean;
    FStrayWrote: TDictionary<string, Boolean>;
    FInstalledWrote: TDictionary<string, Boolean>;
    FExplicitWrote: TDictionary<string, Boolean>;
    procedure RefuseCase(const pVerb: string);
    class procedure ControlCase(const pOut, pWhat, pVerb: string);
  public
    /// <summary>Builds the scratch engines and runs every child once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the captured outputs.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>purge-locals: stray engine + config db is refused by the stray rule.</summary>
    [Test] procedure PurgeLocalsRefusedOnStray;
    /// <summary>fb-snapshot: stray engine + config db is refused by the stray rule.</summary>
    [Test] procedure FbSnapshotRefusedOnStray;
    /// <summary>refresh-findings: stray engine + config db is refused by the stray rule.</summary>
    [Test] procedure RefreshFindingsRefusedOnStray;
    /// <summary>reconcile-project: stray engine + config db is refused by the stray rule.</summary>
    [Test] procedure ReconcileProjectRefusedOnStray;
    /// <summary>compile-check: stray engine + config db is refused by the stray rule.</summary>
    [Test] procedure CompileCheckRefusedOnStray;
    /// <summary>test-store-freshness: stray engine + config db is refused by the stray rule.</summary>
    [Test] procedure StoreFreshnessRefusedOnStray;
    /// <summary>proptree: stray engine + config db answers without write-back and says so.</summary>
    [Test] procedure PropTreeSkipsWriteBackOnStray;
    /// <summary>Positive control: an engine under an install root (LOCALAPPDATA\Programs) is not refused by the stray rule, any verb.</summary>
    [Test] procedure ControlInstalledLayoutNotRefused;
    /// <summary>Positive control: an explicit --db is never refused by the stray rule, any verb.</summary>
    [Test] procedure ControlExplicitDbNotRefused;
    /// <summary>A refused stray run leaves the config db byte-identical: the refusal wrote nothing, for every verb.</summary>
    [Test] procedure StrayRefusalLeavesConfigDbUntouched;
    /// <summary>Positive control: an installed copy's verb run LANDS a write in the config db (bytes changed), so the not-refused text check cannot pass on a verb that writes nowhere.</summary>
    [Test] procedure ControlInstalledWriteLanded;
    /// <summary>Positive control: an explicit --db run LANDS a write in that db (bytes changed), so the not-refused text check cannot pass on a verb that writes nowhere.</summary>
    [Test] procedure ControlExplicitDbWriteLanded;
    /// <summary>Positive control: an installed copy still writes the config db with index.</summary>
    [Test] procedure ControlInstalledIndexStillWrites;
    /// <summary>An engine under %LOCALAPPDATA%\Temp is stray: index refuses, no db.</summary>
    [Test] procedure LocalAppDataTempIsStray;
    /// <summary>A non-isolated copy is stray even when a real %APPDATA% manifest exists.</summary>
    [Test] procedure AppDataManifestAloneDoesNotExempt;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  Winapi.Windows,
  DLT.T2c4.Common,
  DLT.T4e4.Common;

const
  NO_USER_DEFAULTS_ENV = 'DRAGLINT_NO_USER_DEFAULTS';
  MANIFEST_ENV = 'DRAGLINT_MANIFEST';
  LAYOUT_ENV = 'DRAGLINT_LAYOUT';
  EMPTY_INDEXES = '"indexes": { "sections": [] }';
  STRAY_TEXT = 'neither the deployed build';
  VERBS: array[0..6] of string = ('purge-locals', 'fb-snapshot', 'refresh-findings', 'reconcile-project',
    'compile-check', 'test-store-freshness', 'proptree');
  { Verbs whose run against the scratch project changes the db bytes. fb-snapshot (no Firebird here) and proptree
    (no form in the fixture) write nowhere by construction and keep only the not-refused text control. }
  WRITERS: array[0..4] of string = ('purge-locals', 'refresh-findings', 'reconcile-project', 'compile-check',
    'test-store-freshness');
  { Same minus purge-locals: an installed copy running it against the scratch config db is refused by the separate
    tree-ownership rule (its output names it), so it has no landed write to assert there. }
  INSTALLED_WRITERS: array[0..3] of string = ('refresh-findings', 'reconcile-project', 'compile-check',
    'test-store-freshness');

{ Runs pExe with the neutral environment plus pLocal / pRoaming as LOCALAPPDATA / APPDATA ('' = untouched). }
function RunEnv(const pExe, pCwd, pLocal, pRoaming: string; const pArgs: array of string): string;
const
  Cleared: array[0..2] of string = (NO_USER_DEFAULTS_ENV, MANIFEST_ENV, LAYOUT_ENV);
var
  Saved: array[0..4] of string;
begin
  for var I: Integer:= 0 to High(Cleared) do
  begin
    Saved[I]:= GetEnvironmentVariable(Cleared[I]);
    SetEnvironmentVariable(PChar(Cleared[I]), nil);
  end;
  Saved[3]:= GetEnvironmentVariable('LOCALAPPDATA');
  Saved[4]:= GetEnvironmentVariable('APPDATA');
  if pLocal <> '' then SetEnvironmentVariable('LOCALAPPDATA', PChar(pLocal));
  if pRoaming <> '' then SetEnvironmentVariable('APPDATA', PChar(pRoaming));
  try
    Result:= TT4.OutOf(pExe, pCwd, pArgs);
  finally
    for var I: Integer:= 0 to High(Cleared) do
      if Saved[I] <> '' then SetEnvironmentVariable(PChar(Cleared[I]), PChar(Saved[I]));
    SetEnvironmentVariable('LOCALAPPDATA', PChar(Saved[3]));
    SetEnvironmentVariable('APPDATA', PChar(Saved[4]));
  end;
end;

{ MD5 of the db file ('' when missing): any change means a verb wrote it. }
function DbDigest(const pDb: string): string;
begin
  if TFile.Exists(pDb) then Result:= THashMD5.GetHashStringFromFile(pDb) else Result:= '';
end;

{ A scratch engine whose drag-lint.json is pManifest; pSub may carry a folder prefix. }
function EngineWith(pFx: TC4Fx; const pSub, pManifest: string): string;
begin
  Result:= TT4.PrivateEngine(pFx, pSub);
  if pManifest <> '' then pFx.Put(pSub + '\drag-lint.json', pManifest);
end;

{ The captured output for pKey; '' (so the assertion fails with the verb named) when that run never happened. }
function Got(pDict: TDictionary<string, string>; const pKey: string): string;
begin
  if not pDict.TryGetValue(pKey, Result) then Result:= '';
end;

{ The arguments of verb pVerb against the project at pProj; pDb '' = no --db (the config db applies). }
function VerbArgs(const pVerb, pProj, pDb: string): TArray<string>;
begin
  if pVerb = 'fb-snapshot' then Result:= [pVerb, '--connection', 'Database=x;DriverID=FB']
  else if pVerb = 'refresh-findings' then Result:= [pVerb, '--project', pProj]
  else if (pVerb = 'reconcile-project') or (pVerb = 'compile-check') then Result:= [pVerb, pProj]
  else if pVerb = 'proptree' then Result:= [pVerb, '--qname', 'uGuard.Twice']
  else Result:= [pVerb];
  if pDb <> '' then Result:= Result + ['--db', pDb];
end;

procedure TDLV230IsoGuard2Test.SetupFixture;
const
  MANIFEST = '{ "settings": { "maxJobs": 1 }, ' + EMPTY_INDEXES + ' }';
var
  Fx: TC4Fx;
begin
  Fx:= TC4Fx.Create('v230isoguard2');
  try
    Fx.Put('w\src\uGuard.pas', 'unit uGuard;'#10'interface'#10'function Twice(pN: Integer): Integer;'#10 +
      'implementation'#10'function Twice(pN: Integer): Integer;'#10'begin'#10'  Result:= pN * 2;'#10'end;'#10'end.'#10);
    Fx.Put('w\P.dpr', 'program P;'#10'uses uGuard in ''src\uGuard.pas'';'#10'begin'#10'end.'#10);
    Fx.Put('w\P.dproj', TT4.Dproj('P.dpr', '', '<DCCReference Include="src\uGuard.pas"/>'));
    var CfgDb: string:= Fx.P('w\cfg.sqlite');
    var Proj: string:= Fx.P('w\P.dproj');
    var Cwd: string:= Fx.P('w');
    var Explicit: string:= Fx.P('w\explicit.sqlite');

    { engines: stray (scratch), installed (under a fake LOCALAPPDATA\Programs), tempcopy (fake LOCALAPPDATA\Temp),
      appdata (stray scratch folder + a real-looking %APPDATA% manifest and no drag-lint.json of its own) }
    var Stray: string:= EngineWith(Fx, 'stray', MANIFEST);
    var Installed: string:= EngineWith(Fx, 'local\Programs\drag-lint', MANIFEST);
    var InTemp: string:= EngineWith(Fx, 'local\Temp\dl', MANIFEST);
    var AppData: string:= EngineWith(Fx, 'appdata', '');
    Fx.Put('roaming\drag-lint\drag-lint.json', MANIFEST);
    var Local: string:= Fx.P('local');
    var Roaming: string:= Fx.P('roaming');

    { the config db: built explicitly by the stray engine (an explicit --db always writes), chosen by the defaults file afterwards }
    RunEnv(Stray, Cwd, '', '', ['index', Fx.P('w\src'), '--db', CfgDb]);
    Fx.Put('w\.drag-lint.json', '{"db": "' + CfgDb.Replace('\', '/') + '"}');

    FStray:= TDictionary<string, string>.Create;
    FInstalled:= TDictionary<string, string>.Create;
    FExplicit:= TDictionary<string, string>.Create;
    FStrayWrote:= TDictionary<string, Boolean>.Create;
    FInstalledWrote:= TDictionary<string, Boolean>.Create;
    FExplicitWrote:= TDictionary<string, Boolean>.Create;
    TFile.Copy(CfgDb, Explicit);
    for var V: string in VERBS do
    begin
      var Before: string:= DbDigest(CfgDb);
      FStray.Add(V, RunEnv(Stray, Cwd, '', '', VerbArgs(V, Proj, '')));
      FStrayWrote.Add(V, DbDigest(CfgDb) <> Before);
      Before:= DbDigest(CfgDb);
      FInstalled.Add(V, RunEnv(Installed, Cwd, Local, '', VerbArgs(V, Proj, '')));
      FInstalledWrote.Add(V, DbDigest(CfgDb) <> Before);
      Before:= DbDigest(Explicit);
      FExplicit.Add(V, RunEnv(Stray, Cwd, '', '', VerbArgs(V, Proj, Explicit)));
      FExplicitWrote.Add(V, DbDigest(Explicit) <> Before);
    end;

    { tightened exemption: index into the config db by an engine under LOCALAPPDATA\Temp, and by a stray copy with a real APPDATA manifest }
    Fx.Put('t1\src\uGuard.pas', 'unit uGuard;'#10'interface'#10'implementation'#10'end.'#10);
    var Db1: string:= Fx.P('t1\c.sqlite');
    Fx.Put('t1\.drag-lint.json', '{"db": "' + Db1.Replace('\', '/') + '"}');
    FTempOut:= RunEnv(InTemp, Fx.P('t1'), Local, '', ['index', Fx.P('t1\src')]);
    FTempIndexed:= TFile.Exists(Db1);
    Fx.Put('t2\src\uGuard.pas', 'unit uGuard;'#10'interface'#10'implementation'#10'end.'#10);
    var Db2: string:= Fx.P('t2\c.sqlite');
    Fx.Put('t2\.drag-lint.json', '{"db": "' + Db2.Replace('\', '/') + '"}');
    FAppDataOut:= RunEnv(AppData, Fx.P('t2'), '', Roaming, ['index', Fx.P('t2\src')]);
    FAppDataIndexed:= TFile.Exists(Db2);
    Fx.Put('t3\src\uGuard.pas', 'unit uGuard;'#10'interface'#10'implementation'#10'end.'#10);
    var Db3: string:= Fx.P('t3\c.sqlite');
    Fx.Put('t3\.drag-lint.json', '{"db": "' + Db3.Replace('\', '/') + '"}');
    RunEnv(Installed, Fx.P('t3'), Local, '', ['index', Fx.P('t3\src')]);
    FInstIndexed:= TFile.Exists(Db3);
  finally
    Fx.Free;
  end;
end;

procedure TDLV230IsoGuard2Test.TearDownFixture;
begin
  FStray.Free;
  FInstalled.Free;
  FExplicit.Free;
  FStrayWrote.Free;
  FInstalledWrote.Free;
  FExplicitWrote.Free;
end;

procedure TDLV230IsoGuard2Test.RefuseCase(const pVerb: string);
begin
  Assert.IsTrue(Got(FStray, pVerb).Contains(STRAY_TEXT) and Got(FStray, pVerb).Contains('refusing to write'), pVerb + ': ' + Got(FStray, pVerb));
end;

class procedure TDLV230IsoGuard2Test.ControlCase(const pOut, pWhat, pVerb: string);
begin
  Assert.IsFalse(pOut.Contains(STRAY_TEXT), pWhat + ' ' + pVerb + ' hit the stray rule: ' + pOut);
end;

procedure TDLV230IsoGuard2Test.PurgeLocalsRefusedOnStray;
begin
  RefuseCase('purge-locals');
end;

procedure TDLV230IsoGuard2Test.FbSnapshotRefusedOnStray;
begin
  RefuseCase('fb-snapshot');
end;

procedure TDLV230IsoGuard2Test.RefreshFindingsRefusedOnStray;
begin
  RefuseCase('refresh-findings');
end;

procedure TDLV230IsoGuard2Test.ReconcileProjectRefusedOnStray;
begin
  RefuseCase('reconcile-project');
end;

procedure TDLV230IsoGuard2Test.CompileCheckRefusedOnStray;
begin
  RefuseCase('compile-check');
end;

procedure TDLV230IsoGuard2Test.StoreFreshnessRefusedOnStray;
begin
  RefuseCase('test-store-freshness');
end;

procedure TDLV230IsoGuard2Test.PropTreeSkipsWriteBackOnStray;
begin
  Assert.IsTrue(Got(FStray, 'proptree').Contains('write-back skipped'), Got(FStray, 'proptree'));
end;

procedure TDLV230IsoGuard2Test.ControlInstalledLayoutNotRefused;
begin
  for var V: string in VERBS do
  begin
    ControlCase(Got(FInstalled, V), 'installed', V);
    Assert.IsFalse(Got(FInstalled, V).Contains('write-back skipped'), 'installed proptree skipped write-back: ' + Got(FInstalled, V));
  end;
end;

procedure TDLV230IsoGuard2Test.ControlExplicitDbNotRefused;
begin
  for var V: string in VERBS do
  begin
    ControlCase(Got(FExplicit, V), 'explicit --db', V);
    Assert.IsFalse(Got(FExplicit, V).Contains('write-back skipped'), 'explicit-db proptree skipped write-back: ' + Got(FExplicit, V));
  end;
end;

procedure TDLV230IsoGuard2Test.StrayRefusalLeavesConfigDbUntouched;
begin
  for var V: string in VERBS do
    Assert.IsFalse(FStrayWrote[V], V + ': a refused stray run changed the config db');
end;

procedure TDLV230IsoGuard2Test.ControlInstalledWriteLanded;
begin
  for var V: string in INSTALLED_WRITERS do
    Assert.IsTrue(FInstalledWrote[V], V + ': the installed run did not change the config db: ' + Got(FInstalled, V));
end;

procedure TDLV230IsoGuard2Test.ControlExplicitDbWriteLanded;
begin
  for var V: string in WRITERS do
    Assert.IsTrue(FExplicitWrote[V], V + ': the explicit --db run did not change that db: ' + Got(FExplicit, V));
end;

procedure TDLV230IsoGuard2Test.ControlInstalledIndexStillWrites;
begin
  Assert.IsTrue(FInstIndexed, 'an engine under LOCALAPPDATA\Programs did not write the config db');
end;

procedure TDLV230IsoGuard2Test.LocalAppDataTempIsStray;
begin
  Assert.IsFalse(FTempIndexed, 'an engine under LOCALAPPDATA\Temp wrote the config db');
  Assert.IsTrue(FTempOut.Contains(STRAY_TEXT), FTempOut);
end;

procedure TDLV230IsoGuard2Test.AppDataManifestAloneDoesNotExempt;
begin
  Assert.IsFalse(FAppDataIndexed, 'a stray copy with a real APPDATA manifest wrote the config db');
  Assert.IsTrue(FAppDataOut.Contains(STRAY_TEXT), FAppDataOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230IsoGuard2Test);

end.
