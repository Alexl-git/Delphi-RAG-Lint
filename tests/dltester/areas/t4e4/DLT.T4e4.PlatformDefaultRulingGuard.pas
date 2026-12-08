unit DLT.T4e4.PlatformDefaultRulingGuard;

/// <summary>Twin of run_platform_default_ruling_guard.ps1 (owner ruling a3, L-C20 / E-C20-DEFAULTS-RULING): the project file's current platform is decisive, and a project that names no platform (no .dproj, an XE-era .dproj, an AnyCPU .dproj) is Win32; an explicit --platform wins; `index --all` sections and `cycles --fix` follow the same ruling.</summary>
/// <remarks>17 runner checks -> 17 tests, 1:1: six cases x (Preprocess platform, fingerprint plat) = 12, three `index --all` section fingerprints, two `cycles --fix` JSON platforms. The runner works with a private engine copy and its own drag-lint.json (defaultPlatform Win32, outDir scratch, sections only scratch projects); the twin does the same (TT4.PrivateEngine copy in the scratch folder, manifest naming scratch paths only), so no real manifest or real DB can be touched. `cycles --fix` runs through TT4eDcc.GatedRun (the verb may reach a compiler on a project with cycles; these fixtures have none). Category t4e4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_platform_default_ruling_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e4')]
  TDLT4e4PlatformDefaultRulingGuardTest = class
  strict private
    FRec: TC4Rec;
    procedure Chk(const pKey: string; pOk: Boolean; const pDetail: string = '');
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1PlatformDefaultRulingGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Process,
  DLT.T4e.Dcc,
  DLT.T4e4.Common;

const
  KEYS: array[0..16] of string = (
  'xe.i',
  'xe.f',
  'd2007.i',
  'd2007.f',
  'd7.i',
  'd7.f',
  'w32.i',
  'w32.f',
  'w64.i',
  'w64.f',
  'w64arg.i',
  'w64arg.f',
  's.xe',
  's.w32',
  's.w64',
  'c.xe',
  'c.w64');
  CHECKS: array[0..16] of string = (
  'xe index Preprocess platform = win32',
  'xe fingerprint plat = win32',
  'd2007 index Preprocess platform = win32',
  'd2007 fingerprint plat = win32',
  'd7 index Preprocess platform = win32',
  'd7 fingerprint plat = win32',
  'w32 index Preprocess platform = win32',
  'w32 fingerprint plat = win32',
  'w64 index Preprocess platform = win64',
  'w64 fingerprint plat = win64',
  'w64arg index Preprocess platform = win32',
  'w64arg fingerprint plat = win32',
  'xe index --all section fingerprint plat = win32',
  'w32 index --all section fingerprint plat = win32',
  'w64 index --all section fingerprint plat = win64',
  'xe cycles --fix JSON platform = win32',
  'w64 cycles --fix JSON platform = win64');

type
  /// <summary>One case of the runner's table.</summary>
  TPlatCase = record
    Key: string;
    Dproj: string;
    Arg: string;
    Want: string;
  end;

const
  DPROJ_XE = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10'  <PropertyGroup>'#10 +
    '    <ProjectGuid>{6F1C2E1A-3B7D-4C55-9A0E-2D1F7A9B0C11}</ProjectGuid>'#10'    <ProjectVersion>12.3</ProjectVersion>'#10 +
    '    <MainSource>App.dpr</MainSource>'#10'    <Config Condition="~$(Config)~==~~">Debug</Config>'#10 +
    '    <DCC_DCCCompiler>DCC32</DCC_DCCCompiler>'#10'  </PropertyGroup>'#10'</Project>'#10;
  DPROJ_2007 = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10'  <PropertyGroup>'#10 +
    '    <ProjectGuid>{0B6C3D52-8E44-4E0F-B1A2-77C9D3E4F512}</ProjectGuid>'#10 +
    '    <Configuration Condition=" ~$(Configuration)~ == ~~ ">Debug</Configuration>'#10 +
    '    <Platform Condition=" ~$(Platform)~ == ~~ ">AnyCPU</Platform>'#10 +
    '    <DCC_DCCCompiler>DCC32</DCC_DCCCompiler>'#10'    <MainSource>App.dpr</MainSource>'#10'  </PropertyGroup>'#10'</Project>'#10;

/// <summary>The runner's DprojFor: an active-platform .dproj.</summary>
function DprojFor(const pPlat: string): string;
begin
  Result:= ('<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10'  <PropertyGroup>'#10'    <MainSource>App.dpr</MainSource>'#10 +
    '    <Config Condition="~$(Config)~==~~">Debug</Config>'#10'    <Platform Condition="~$(Platform)~==~~">' + pPlat + '</Platform>'#10 +
    '  </PropertyGroup>'#10'</Project>'#10).Replace('~', '''');
end;

function Mk(const pKey, pDproj, pArg, pWant: string): TPlatCase;
begin
  Result.Key:= pKey;
  Result.Dproj:= pDproj;
  Result.Arg:= pArg;
  Result.Want:= pWant;
end;

function Cases: TArray<TPlatCase>;
begin
  Result:= [
    Mk('xe', DPROJ_XE.Replace('~', ''''), '', 'win32'),
    Mk('d2007', DPROJ_2007.Replace('~', ''''), '', 'win32'),
    Mk('d7', '', '', 'win32'),
    Mk('w32', DprojFor('Win32'), '', 'win32'),
    Mk('w64', DprojFor('Win64'), '', 'win64'),
    Mk('w64arg', DprojFor('Win64'), 'Win32', 'win32')];
end;

function WantOf(const pKey: string): string;
begin
  Result:= '';
  for var C: TPlatCase in Cases do
    if C.Key = pKey then
      Result:= C.Want;
end;

function Fingerprint(const pExe, pCwd, pDb: string): string;
begin
  var Row: string:= TT4.OutOf(pExe, pCwd, ['sql', '--query', 'select value from schema_meta where key=''indexer_fingerprint''', '--db', pDb]);
  var M: TMatch:= TRegEx.Match(Row, 'plat=([A-Za-z0-9]*)', [roIgnoreCase]);
  Result:= (if M.Success then M.Groups[1].Value.ToLowerInvariant else '');
end;

/// <summary>Records one runner check by its short key (the position in KEYS names the full id).</summary>
procedure TDLT4e4PlatformDefaultRulingGuardTest.Chk(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(CHECKS[IndexStr(pKey, KEYS)], pOk, pDetail);
end;

procedure TDLT4e4PlatformDefaultRulingGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e4platformdefaultrulingguard');
  try
    var Eng: string:= TT4.PrivateEngine(Fx, 'eng');
    var OutDir: string:= Fx.P('out');
    TDirectory.CreateDirectory(OutDir);
    var O: string:= OutDir.Replace('\', '/');
    Fx.Put('eng\drag-lint.json', '{ "settings": { "defaultPlatform": "Win32", "maxJobs": 1 }, "indexes": { "outDir": "' + O + '", "sections": [] } }');
    var ProjOf: TDictionary<string, string>:= TDictionary<string, string>.Create;
    try
      for var C: TPlatCase in Cases do
      begin
        var App: string:= Fx.P('app_' + C.Key);
        Fx.Put('app_' + C.Key + '\App.dpr', TT4.L(['program App;', '', 'uses', '  UMain in ''UMain.pas'';', '', 'begin', 'end.']));
        Fx.Put('app_' + C.Key + '\UMain.pas', TT4.L(['unit UMain;', '', 'interface', '', 'procedure Hello;', '', 'implementation', '', 'procedure Hello;', 'begin', 'end;', '', 'end.']));
        var Proj: string:= TPath.Combine(App, 'App.dpr');
        if C.Dproj <> '' then
        begin
          Fx.Put('app_' + C.Key + '\App.dproj', C.Dproj);
          Proj:= TPath.Combine(App, 'App.dproj');
        end;
        ProjOf.Add(C.Key, Proj);
        var Db: string:= TPath.Combine(OutDir, C.Key + '.sqlite');
        var Args: TArray<string>:= ['index', '--project', Proj, '--db', Db];
        if C.Arg <> '' then
          Args:= Args + ['--platform', C.Arg];
        var Txt: string:= TT4.OutOf(Eng, Fx.Work, Args);
        var M: TMatch:= TRegEx.Match(Txt, 'Preprocess: ON[^\r\n]*platform=([A-Za-z0-9]+)', [roIgnoreCase]);
        var Pp: string:= (if M.Success then M.Groups[1].Value.ToLowerInvariant else '');
        var Fp: string:= Fingerprint(Eng, Fx.Work, Db);
        Chk(C.Key + '.i', Pp = C.Want, 'got ''' + Pp + '''');
        Chk(C.Key + '.f', Fp = C.Want, 'got ''' + Fp + '''');
      end;
      // index --all: a manifest project section names no platform -> the section's .dproj decides.
      for var K: string in ['xe', 'w32', 'w64'] do
      begin
        var SecDb: string:= TPath.Combine(OutDir, 'sec_' + K + '.sqlite');
        Fx.Put('eng\drag-lint.json', '{ "settings": { "defaultPlatform": "Win32", "maxJobs": 1 }, "indexes": { "outDir": "' + O + '", "sections": [ { "name": "Sec_' + K +
          '", "db": "sec_' + K + '.sqlite", "include": ["' + ProjOf[K].Replace('\', '/') + '"] } ] } }');
        TT4.OutOf(Eng, Fx.Work, ['index', '--all', '--only', 'Sec_' + K]);
        var Fp: string:= Fingerprint(Eng, Fx.Work, SecDb);
        Chk('s.' + K, Fp = WantOf(K), 'got ''' + Fp + '''');
      end;
      for var K: string in ['xe', 'w64'] do
      begin
        var R: TDLProcResult:= TT4eDcc.GatedRun(Eng, ['cycles', '--fix', '--project', ProjOf[K], '--db', TPath.Combine(OutDir, K + '.sqlite'), '--format', 'json'], Fx.Work);
        var M: TMatch:= TRegEx.Match(R.Both, '"platform"\s*:\s*"([^"]*)"');
        Chk('c.' + K, M.Success and (M.Groups[1].Value = WantOf(K)), 'got ''' + M.Groups[1].Value + '''');
      end;
    finally
      ProjOf.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e4PlatformDefaultRulingGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e4PlatformDefaultRulingGuardTest.T1PlatformDefaultRulingGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order.</summary>
function Ids: TArray<string>;
begin
  Result:= [];
  for var C: string in CHECKS do
    Result:= Result + [C];
end;

initialization
  TC4Registry.Add('T1PlatformDefaultRulingGuardCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e4PlatformDefaultRulingGuardTest);

end.