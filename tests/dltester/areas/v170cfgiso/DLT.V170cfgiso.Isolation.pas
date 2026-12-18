unit DLT.V170cfgiso.Isolation;

/// <summary>1.70 lane CFGISOLATE: an engine copy whose own drag-lint.json says
/// <c>"isolated": true</c> reads no shared configuration -- no <c>.drag-lint.json</c> found by
/// walking up from its working folder, no %APPDATA% manifest of layout v2 -- and the library
/// Studio of a project defaults to the one the engine's manifest names (<c>settings.studio</c>),
/// else to Delphi 13 (BDS 37.0) when installed, else to the NEWEST installed BDS.</summary>
/// <remarks>New test (no PowerShell runner). Category v170cfgiso. Every run uses a private
/// engine copy in a scratch folder with a fake manifest, a fake %APPDATA% and a BDS registry
/// fixture (DRAGLINT_TEST_BDS_REGISTRY); no real config or DB is read or written. Each
/// isolation assertion has a positive control: the same run without "isolated" DOES read the
/// shared file. Incident 2026-12-05: a lane engine copy kept the real manifest and wrote 5 ORM3
/// DBs; 2026-12-18: lane engines still printed "(loaded defaults from
/// C:\Projects\.drag-lint.json)" and one indexed with "BDS 23.0 (target Delphi 12)".
/// Environment variables are set in THIS process around one child run and restored at once.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>"isolated": true and the library Studio default (settings.studio / newest installed).</summary>
  [TestFixture]
  [Category('v170cfgiso')]
  TDLV170CfgIsoTest = class
  strict private
    FLocalConfig: string;
    FControlRules: string;
    FIsolatedRules: string;
    FControlWhere: string;
    FIsolatedWhere: string;
    FNewestIndex: string;
    FDprojIndex: string;
    FStudioIndex: string;
  public
    /// <summary>Builds the scratch engines and runs every child once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Positive control: an engine without "isolated" loads the walked-up .drag-lint.json.</summary>
    [Test] procedure ControlLoadsLocalDefaults;
    /// <summary>"isolated": true in the exe-dir drag-lint.json: no walked-up .drag-lint.json is read.</summary>
    [Test] procedure IsolatedSkipsLocalDefaults;
    /// <summary>Positive control: layout v2 with a %APPDATA% manifest picks the appdata one.</summary>
    [Test] procedure ControlLayoutV2PicksAppData;
    /// <summary>"isolated": true: the exe-dir manifest wins over %APPDATA%, and `manifest where`
    /// names the local file's effect as "ignored (isolated)".</summary>
    [Test] procedure IsolatedExeDirBeatsAppData;
    /// <summary>No target named, BDS 37.0 not installed: the newest installed BDS (23.0) is used.</summary>
    [Test] procedure DefaultIsNewestInstalled;
    /// <summary>Positive control: a .dproj whose ProjectVersion is Delphi 12 picks BDS 23.0.</summary>
    [Test] procedure ControlDprojTargetPicksItsStudio;
    /// <summary>settings.studio in the engine's manifest beats the .dproj's ProjectVersion.</summary>
    [Test] procedure ConfiguredStudioBeatsDproj;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.T2c4.Common,
  DLT.T4e4.Common;

const
  LOADED = '(loaded defaults from ';
  REG_ENV = 'DRAGLINT_TEST_BDS_REGISTRY';
  LAYOUT_ENV = 'DRAGLINT_LAYOUT';
  APPDATA_ENV = 'APPDATA';
  NO_USER_DEFAULTS_ENV = 'DRAGLINT_NO_USER_DEFAULTS';
  MANIFEST_ENV = 'DRAGLINT_MANIFEST';
  EMPTY_INDEXES = '"indexes": { "sections": [] }';

{ Runs pExe with the given NAME=VALUE environment pairs set for this one child, then restores them. }
function RunWithEnv(const pExe, pCwd: string; const pEnv: array of string; const pArgs: array of string): string;
var
  Saved: TArray<string>;
begin
  SetLength(Saved, Length(pEnv));
  for var I: Integer:= 0 to High(pEnv) do
  begin
    var Name: string:= pEnv[I].Substring(0, pEnv[I].IndexOf('='));
    Saved[I]:= GetEnvironmentVariable(Name);
    SetEnvironmentVariable(PChar(Name), PChar(pEnv[I].Substring(Name.Length + 1)));
  end;
  try
    Result:= TT4.OutOf(pExe, pCwd, pArgs);
  finally
    for var I: Integer:= 0 to High(pEnv) do
    begin
      var Name: string:= pEnv[I].Substring(0, pEnv[I].IndexOf('='));
      if Saved[I] = '' then SetEnvironmentVariable(PChar(Name), nil)
      else SetEnvironmentVariable(PChar(Name), PChar(Saved[I]));
    end;
  end;
end;

{ A JSON string literal body for a Windows path. }
function JsonPath(const pPath: string): string;
begin
  Result:= pPath.Replace('\', '\\');
end;

procedure TDLV170CfgIsoTest.SetupFixture;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v170cfgiso');
  try
    { the caller's own settings must not leak into a control }
    var Neutral: TArray<string>:= [NO_USER_DEFAULTS_ENV + '=', MANIFEST_ENV + '=', LAYOUT_ENV + '='];

    { 1. walked-up .drag-lint.json }
    var Plain: string:= TT4.PrivateEngine(Fx, 'plain');
    Fx.Put('plain\drag-lint.json', '{ "settings": { "maxJobs": 1 }, ' + EMPTY_INDEXES + ' }');
    var Iso: string:= TT4.PrivateEngine(Fx, 'iso');
    Fx.Put('iso\drag-lint.json', '{ "isolated": true, "settings": { "maxJobs": 1 }, ' + EMPTY_INDEXES + ' }');
    var Cwd: string:= Fx.P('work');
    Fx.Put('work\.drag-lint.json', '{ "docs": { "allowBlankLineGap": 1 } }');
    FLocalConfig:= TPath.Combine(Cwd, '.drag-lint.json');
    FControlRules := RunWithEnv(Plain, Cwd, Neutral, ['rules']);
    FIsolatedRules:= RunWithEnv(Iso, Cwd, Neutral, ['rules']);

    { 2. layout v2: a %APPDATA%\drag-lint\drag-lint.json would displace the exe-dir file }
    Fx.Put('roaming\drag-lint\drag-lint.json', '{ "settings": { "maxJobs": 2 }, ' + EMPTY_INDEXES + ' }');
    var V2: TArray<string>:= [NO_USER_DEFAULTS_ENV + '=', MANIFEST_ENV + '=', LAYOUT_ENV + '=v2',
      APPDATA_ENV + '=' + Fx.P('roaming')];
    FControlWhere := RunWithEnv(Plain, Cwd, V2, ['manifest', 'where', '--json']);
    FIsolatedWhere:= RunWithEnv(Iso, Cwd, V2, ['manifest', 'where', '--json']);

    { 3. library Studio: a registry fixture with BDS 22.0 and 23.0 only (no 37.0) }
    TDirectory.CreateDirectory(Fx.P('bds22'));
    TDirectory.CreateDirectory(Fx.P('bds23'));
    Fx.Put('reg.json', '{ "22.0": { "RootDir": "' + JsonPath(Fx.P('bds22')) + '" }, ' +
      '"23.0": { "RootDir": "' + JsonPath(Fx.P('bds23')) + '" } }');
    Fx.Put('proj\P.dpr', 'program P;' + #13#10 + 'begin' + #13#10 + 'end.' + #13#10);
    Fx.Put('proj\D.dpr', 'program D;' + #13#10 + 'begin' + #13#10 + 'end.' + #13#10);
    Fx.Put('proj\D.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">' + #13#10 +
      '  <PropertyGroup>' + #13#10 + '    <ProjectVersion>20.3</ProjectVersion>' + #13#10 +
      '    <MainSource>D.dpr</MainSource>' + #13#10 + '  </PropertyGroup>' + #13#10 + '</Project>' + #13#10);
    var Studio: string:= TT4.PrivateEngine(Fx, 'studio');
    Fx.Put('studio\drag-lint.json', '{ "isolated": true, "settings": { "maxJobs": 1, "studio": "22.0" }, ' +
      EMPTY_INDEXES + ' }');
    var Reg: TArray<string>:= Neutral + [REG_ENV + '=' + Fx.P('reg.json')];
    FNewestIndex:= RunWithEnv(Iso, Fx.P('proj'), Reg,
      ['index', '--project', Fx.P('proj\P.dpr'), '--db', Fx.P('newest.sqlite')]);
    FDprojIndex:= RunWithEnv(Iso, Fx.P('proj'), Reg,
      ['index', '--project', Fx.P('proj\D.dproj'), '--db', Fx.P('dproj.sqlite')]);
    FStudioIndex:= RunWithEnv(Studio, Fx.P('proj'), Reg,
      ['index', '--project', Fx.P('proj\D.dproj'), '--db', Fx.P('studio.sqlite')]);
  finally
    Fx.Free;
  end;
end;

procedure TDLV170CfgIsoTest.ControlLoadsLocalDefaults;
begin
  Assert.IsTrue(FControlRules.Contains(LOADED + FLocalConfig), 'control did not load ' + FLocalConfig + ': ' + FControlRules);
end;

procedure TDLV170CfgIsoTest.IsolatedSkipsLocalDefaults;
begin
  Assert.IsFalse(FIsolatedRules.Contains(LOADED), '"isolated": true still loaded defaults: ' + FIsolatedRules);
end;

procedure TDLV170CfgIsoTest.ControlLayoutV2PicksAppData;
begin
  Assert.IsTrue(FControlWhere.Contains('"origin":"appdata","exists":true}'), 'control: ' + FControlWhere);
end;

procedure TDLV170CfgIsoTest.IsolatedExeDirBeatsAppData;
begin
  Assert.IsTrue(FIsolatedWhere.Contains('"origin":"exe-dir","exists":true},"candidates"'),
    '"isolated": true did not keep the exe-dir manifest: ' + FIsolatedWhere);
  Assert.IsTrue(FIsolatedWhere.Contains('"effect":"ignored (isolated)"'), 'local effect: ' + FIsolatedWhere);
end;

procedure TDLV170CfgIsoTest.DefaultIsNewestInstalled;
begin
  Assert.IsTrue(FNewestIndex.Contains('Library path: BDS 23.0 (newest installed)'), FNewestIndex);
end;

procedure TDLV170CfgIsoTest.ControlDprojTargetPicksItsStudio;
begin
  Assert.IsTrue(FDprojIndex.Contains('Library path: BDS 23.0 (target Delphi 12)'), FDprojIndex);
end;

procedure TDLV170CfgIsoTest.ConfiguredStudioBeatsDproj;
begin
  Assert.IsTrue(FStudioIndex.Contains('Library path: BDS 22.0 (settings.studio)'), FStudioIndex);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170CfgIsoTest);

end.
