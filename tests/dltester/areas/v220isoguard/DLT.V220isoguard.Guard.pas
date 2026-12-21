unit DLT.V220isoguard.Guard;

/// <summary>2.2 lane ISOGUARD (owner decision: fail closed). (1) An "isolated" key that sits under
/// "settings" or is not a JSON boolean is warned about on stderr (file + fix) and treated as
/// <c>"isolated": true</c>. (2) An engine that is neither the deployed build (exe folder
/// third_party\dll-win32|dll-win64) nor isolated REFUSES (exit 2, nothing written) to index into a
/// db that a .drag-lint.json "db" key chose; an explicit --db, a deployed-layout engine and an
/// isolated engine still write.</summary>
/// <remarks>New test (no PowerShell runner). Category v220isoguard. Every child is a private engine
/// copy in a scratch folder (TT4.PrivateEngine) with scratch config files; the machine-wide
/// C:\Projects\.drag-lint.json is never read (cwd is scratch, DRAGLINT_NO_USER_DEFAULTS cleared, and the walk
/// stops at the first scratch file) and never written. Each refusal has a positive control that writes.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Fail-closed isolation and the stray-engine write guard.</summary>
  [TestFixture]
  [Category('v220isoguard')]
  TDLV220IsoGuardTest = class
  strict private
    FMisplacedRules: string;
    FStringRules: string;
    FBoolRules: string;
    FFalseRules: string;
    FStrayOut: string;
    FStrayDbExists: Boolean;
    FExplicitOut: string;
    FExplicitDbExists: Boolean;
    FDeployedDbExists: Boolean;
    FIsolatedOut: string;
    FIsolatedDbExists: Boolean;
    FReadOut: string;
    FInstalledDbExists: Boolean;
  public
    /// <summary>Builds the scratch engines and runs every child once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>"isolated" under "settings": the walked-up defaults are not read, one warning names the file and the fix.</summary>
    [Test] procedure MisplacedKeyWarnsAndIsolates;
    /// <summary>"isolated": "true" (a string) is treated as true, with the warning.</summary>
    [Test] procedure StringKeyWarnsAndIsolates;
    /// <summary>Positive control: a real top-level true isolates silently.</summary>
    [Test] procedure ControlBooleanTrueIsSilent;
    /// <summary>Positive control: top-level false (and no misplaced key) does NOT isolate and does not warn.</summary>
    [Test] procedure ControlBooleanFalseDoesNotIsolate;
    /// <summary>A stray engine with a defaults-file "db" refuses to index: exit text, no db file.</summary>
    [Test] procedure StrayEngineRefusesConfigDbWrite;
    /// <summary>Positive control: the same stray engine with an explicit --db writes.</summary>
    [Test] procedure ControlExplicitDbStillWrites;
    /// <summary>Positive control: a deployed-layout engine (third_party\dll-win64) honours the config db.</summary>
    [Test] procedure ControlDeployedLayoutStillWrites;
    /// <summary>Positive control: an isolated engine reads no defaults file, so it never takes a config db.</summary>
    [Test] procedure ControlIsolatedEngineIgnoresConfigDb;
    /// <summary>Positive control: an installed-layout copy (exe under an install root, here a fake %LOCALAPPDATA%\Programs) honours the config db.</summary>
    [Test] procedure ControlInstalledLayoutStillWrites;
    /// <summary>Reads stay allowed: a stray engine answers a read verb with the config db.</summary>
    [Test] procedure StrayEngineStillReads;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.T2c4.Common,
  DLT.T4e4.Common;

const
  NO_USER_DEFAULTS_ENV = 'DRAGLINT_NO_USER_DEFAULTS';
  MANIFEST_ENV = 'DRAGLINT_MANIFEST';
  LAYOUT_ENV = 'DRAGLINT_LAYOUT';
  EMPTY_INDEXES = '"indexes": { "sections": [] }';
  LOADED = '(loaded defaults from ';

{ Runs pExe with the given NAME=VALUE environment pairs set for this one child, then restores them. }
function RunNeutral(const pExe, pCwd: string; const pArgs: array of string): string;
const
  Names: array[0..2] of string = (NO_USER_DEFAULTS_ENV, MANIFEST_ENV, LAYOUT_ENV);
var
  Saved: array[0..2] of string;
begin
  for var I: Integer:= 0 to High(Names) do
  begin
    Saved[I]:= GetEnvironmentVariable(Names[I]);
    SetEnvironmentVariable(PChar(Names[I]), nil);
  end;
  try
    Result:= TT4.OutOf(pExe, pCwd, pArgs);
  finally
    for var I: Integer:= 0 to High(Names) do
      if Saved[I] <> '' then SetEnvironmentVariable(PChar(Names[I]), PChar(Saved[I]));
  end;
end;

{ RunNeutral with LOCALAPPDATA pointing at pLocal (the install root the engine is under). }
function RunWithAppData(const pExe, pCwd, pLocal: string; const pArgs: array of string): string;
begin
  var Saved: string:= GetEnvironmentVariable('LOCALAPPDATA');
  SetEnvironmentVariable('LOCALAPPDATA', PChar(pLocal));
  try
    Result:= RunNeutral(pExe, pCwd, pArgs);
  finally
    SetEnvironmentVariable('LOCALAPPDATA', PChar(Saved));
  end;
end;

{ A scratch engine whose drag-lint.json is pManifest; pSub may carry a folder prefix (deployed layout). }
function EngineWith(pFx: TC4Fx; const pSub, pManifest: string): string;
begin
  Result:= TT4.PrivateEngine(pFx, pSub);
  if pManifest <> '' then pFx.Put(pSub + '\drag-lint.json', pManifest);
end;

{ A one-unit source folder under pFx. }
procedure PutSrc(pFx: TC4Fx; const pName: string);
begin
  pFx.Put(pName + '\uGuard.pas', 'unit uGuard;'#10'interface'#10'function Twice(pN: Integer): Integer;'#10 +
    'implementation'#10'function Twice(pN: Integer): Integer;'#10'begin'#10'  Result:= pN * 2;'#10'end;'#10'end.'#10);
end;

procedure TDLV220IsoGuardTest.SetupFixture;
var
  Fx: TC4Fx;
begin
  Fx:= TC4Fx.Create('v220isoguard');
  try
    { 1. fail-closed key: a walked-up .drag-lint.json would be loaded by a plain engine (positive control) }
    Fx.Put('work\.drag-lint.json', '{ "docs": { "allowBlankLineGap": 1 } }');
    var Cwd: string:= Fx.P('work');
    var Misplaced: string:= EngineWith(Fx, 'misplaced', '{ "settings": { "isolated": true, "maxJobs": 1 }, ' + EMPTY_INDEXES + ' }');
    var AsString: string:= EngineWith(Fx, 'asstring', '{ "isolated": "true", "settings": { "maxJobs": 1 }, ' + EMPTY_INDEXES + ' }');
    var AsBool: string:= EngineWith(Fx, 'asbool', '{ "isolated": true, "settings": { "maxJobs": 1 }, ' + EMPTY_INDEXES + ' }');
    var AsFalse: string:= EngineWith(Fx, 'asfalse', '{ "isolated": false, "settings": { "maxJobs": 1 }, ' + EMPTY_INDEXES + ' }');
    FMisplacedRules:= RunNeutral(Misplaced, Cwd, ['rules']);
    FStringRules:= RunNeutral(AsString, Cwd, ['rules']);
    FBoolRules:= RunNeutral(AsBool, Cwd, ['rules']);
    FFalseRules:= RunNeutral(AsFalse, Cwd, ['rules']);

    { 2. stray engine + a defaults-file db. The config sits in the folder that holds the target (otherwise
         index ignores the key with a warning, INBOX 2026-09-29 4b-1), so the guard is what decides. }
    var Stray: string:= EngineWith(Fx, 'stray', '{ "settings": { "maxJobs": 1 }, ' + EMPTY_INDEXES + ' }');
    PutSrc(Fx, 's1\src');
    var CfgDb: string:= Fx.P('s1\cfg.sqlite');
    Fx.Put('s1\.drag-lint.json', '{"db": "' + CfgDb.Replace('\', '/') + '"}');
    FStrayOut:= RunNeutral(Stray, Fx.P('s1'), ['index', Fx.P('s1\src')]);
    FStrayDbExists:= TFile.Exists(CfgDb);

    var ExplicitDb: string:= Fx.P('s1\explicit.sqlite');
    FExplicitOut:= RunNeutral(Stray, Fx.P('s1'), ['index', Fx.P('s1\src'), '--db', ExplicitDb]);
    FExplicitDbExists:= TFile.Exists(ExplicitDb);

    { 3. deployed layout: the engine copy sits in <scratch>\repo\third_party\dll-win64 }
    var Deployed: string:= EngineWith(Fx, 'repo\third_party\dll-win64', '{ "settings": { "maxJobs": 1 }, ' + EMPTY_INDEXES + ' }');
    PutSrc(Fx, 's2\src');
    var DeployedDb: string:= Fx.P('s2\deployed.sqlite');
    Fx.Put('s2\.drag-lint.json', '{"db": "' + DeployedDb.Replace('\', '/') + '"}');
    RunNeutral(Deployed, Fx.P('s2'), ['index', Fx.P('s2\src')]);
    FDeployedDbExists:= TFile.Exists(DeployedDb);

    { 4. isolated engine: the config db is never read }
    var Iso: string:= EngineWith(Fx, 'iso', '{ "isolated": true, "settings": { "maxJobs": 1 }, ' + EMPTY_INDEXES + ' }');
    PutSrc(Fx, 's3\src');
    var IsoDb: string:= Fx.P('s3\iso.sqlite');
    Fx.Put('s3\.drag-lint.json', '{"db": "' + IsoDb.Replace('\', '/') + '"}');
    FIsolatedOut:= RunNeutral(Iso, Fx.P('s3'), ['index', Fx.P('s3\src')]);
    FIsolatedDbExists:= TFile.Exists(IsoDb);

    { 4b. installed layout: the exe folder is under an install root (2.3 ISOGUARD2: a real %APPDATA% manifest alone no longer
         exempts a copy; a fake %LOCALAPPDATA%\Programs stands in for the install root) }
    var Inst: string:= EngineWith(Fx, 'local\Programs\drag-lint', '{ "settings": { "maxJobs": 1 }, ' + EMPTY_INDEXES + ' }');
    PutSrc(Fx, 's4\src');
    var InstDb: string:= Fx.P('s4\inst.sqlite');
    Fx.Put('s4\.drag-lint.json', '{"db": "' + InstDb.Replace('\', '/') + '"}');
    RunWithAppData(Inst, Fx.P('s4'), Fx.P('local'), ['index', Fx.P('s4\src')]);
    FInstalledDbExists:= TFile.Exists(InstDb);

    { 5. reads: the stray engine may still read the config db (built by the deployed engine in step 3) }
    FReadOut:= RunNeutral(Stray, Fx.P('s2'), ['query', '--name', 'Twice']);
  finally
    Fx.Free;
  end;
end;

procedure TDLV220IsoGuardTest.MisplacedKeyWarnsAndIsolates;
begin
  Assert.IsFalse(FMisplacedRules.Contains(LOADED), 'misplaced key still loaded defaults: ' + FMisplacedRules);
  Assert.IsTrue(FMisplacedRules.Contains('drag-lint.json') and FMisplacedRules.Contains('under "settings"') and
    FMisplacedRules.Contains('top-level key'), 'no warning naming file and fix: ' + FMisplacedRules);
end;

procedure TDLV220IsoGuardTest.StringKeyWarnsAndIsolates;
begin
  Assert.IsFalse(FStringRules.Contains(LOADED), 'string key still loaded defaults: ' + FStringRules);
  Assert.IsTrue(FStringRules.Contains('must be a JSON boolean') and FStringRules.Contains('"true"'), 'no warning: ' + FStringRules);
end;

procedure TDLV220IsoGuardTest.ControlBooleanTrueIsSilent;
begin
  Assert.IsFalse(FBoolRules.Contains(LOADED), FBoolRules);
  Assert.IsFalse(FBoolRules.Contains('WARNING'), 'a correct key must not warn: ' + FBoolRules);
end;

procedure TDLV220IsoGuardTest.ControlBooleanFalseDoesNotIsolate;
begin
  Assert.IsTrue(FFalseRules.Contains(LOADED), 'isolated:false must still load defaults: ' + FFalseRules);
  Assert.IsFalse(FFalseRules.Contains('isolated'), 'isolated:false must not warn: ' + FFalseRules);
end;

procedure TDLV220IsoGuardTest.StrayEngineRefusesConfigDbWrite;
begin
  Assert.IsFalse(FStrayDbExists, 'the stray engine wrote the config db');
  Assert.IsTrue(FStrayOut.Contains('refusing to write') and FStrayOut.Contains('--db') and FStrayOut.Contains('exit 2'), FStrayOut);
end;

procedure TDLV220IsoGuardTest.ControlExplicitDbStillWrites;
begin
  Assert.IsTrue(FExplicitDbExists, 'explicit --db did not write: ' + FExplicitOut);
  Assert.IsFalse(FExplicitOut.Contains('refusing to write'), FExplicitOut);
end;

procedure TDLV220IsoGuardTest.ControlDeployedLayoutStillWrites;
begin
  Assert.IsTrue(FDeployedDbExists, 'a deployed-layout engine did not honour the config db');
end;

procedure TDLV220IsoGuardTest.ControlIsolatedEngineIgnoresConfigDb;
begin
  Assert.IsFalse(FIsolatedDbExists, 'isolated engine took the config db: ' + FIsolatedOut);
  Assert.IsFalse(FIsolatedOut.Contains('refusing to write'), FIsolatedOut);
end;

procedure TDLV220IsoGuardTest.ControlInstalledLayoutStillWrites;
begin
  Assert.IsTrue(FInstalledDbExists, 'an installed-layout engine did not honour the config db');
end;

procedure TDLV220IsoGuardTest.StrayEngineStillReads;
begin
  Assert.IsFalse(FReadOut.Contains('refusing to write'), FReadOut);
  Assert.IsTrue(FReadOut.Contains('Twice'), 'the read verb did not answer from the config db: ' + FReadOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220IsoGuardTest);

end.
