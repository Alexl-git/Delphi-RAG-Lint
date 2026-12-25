unit DLT.T4e5.IndexAllProjectVersion;

/// <summary>Twin of run_index_all_project_version.ps1: every project is preprocessed for its OWN Delphi: the .dproj ProjectVersion picks VER<N>0 / CompilerVersion (index --project, index --all sequential and --jobs 2, --target-compiler beating the section, a section without ProjectVersion keeping the installed Delphi, ProjectVersion 20.5 = Delphi 13, pp-profile --dproj).</summary>
/// <remarks>22 runner checks -> 22 tests, 1:1 (one test per Check of the runner, ids in the runner's order). Env BDS is pinned to a fake ...\Studio\37.0 (and ...\23.0 for block 6) around the spawned children and restored after. The manifest of `index --all --config` is written into scratch and names scratch sections only; outDir is scratch. The runner's 22 runtime checks (two --jobs passes) -> 22 tests. Scratch is a TDLWorkDir folder; engine calls are spawned processes against the lane engine (DLTESTER_ENGINE_EXE), --db always on scratch. No compiler is started. Category t4e5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_all_project_version.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e5')]
  TDLT4e5IndexAllProjectVersionTest = class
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
    procedure T1IndexAllProjectVersionCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4e5.Common;

const
  KEYS: array[0..21] of string = (
  'B1A',
  'B1B',
  'B1C',
  'J1A',
  'J1B',
  'J1C',
  'J1D',
  'J1E',
  'J1F',
  'J1G',
  'J2A',
  'J2B',
  'J2C',
  'J2D',
  'J2E',
  'J2F',
  'J2G',
  'B6A',
  'B6B',
  'B6C',
  'B7A',
  'B7B');
  CHECKS: array[0..21] of string = (
  '1. index exits 0',
  '1. ASSERT: --project 18.8 defines VER330 (RioOnly)',
  '1. ASSERT: ... and not VER370 (FlorenceOnly absent)',
  'jobs=1 index --all exits 0',
  'jobs=1 ASSERT: section Rio (18.8) gets VER330',
  'jobs=1 ASSERT: section Flo (20.4) gets VER370',
  'jobs=1 CONTROL: section Bare (no ProjectVersion) keeps the installed 13',
  'jobs=1 tc index --all exits 0',
  'jobs=1 ASSERT: Flo (20.4) under --target-compiler 10.3 gets VER330',
  'jobs=1 ASSERT: Bare under --target-compiler 10.3 gets VER330',
  'jobs=2 index --all exits 0',
  'jobs=2 ASSERT: section Rio (18.8) gets VER330',
  'jobs=2 ASSERT: section Flo (20.4) gets VER370',
  'jobs=2 CONTROL: section Bare (no ProjectVersion) keeps the installed 13',
  'jobs=2 tc index --all exits 0',
  'jobs=2 ASSERT: Flo (20.4) under --target-compiler 10.3 gets VER330',
  'jobs=2 ASSERT: Bare under --target-compiler 10.3 gets VER330',
  '6. index exits 0',
  '6. ASSERT: --project 20.5 on a Delphi 12 box defines VER370 (FlorenceOnly)',
  '6. ASSERT: pp-profile --dproj (20.5) says compilerversion=37 and ver370',
  '7. ASSERT: pp-profile --dproj Rio (18.8) says compilerversion=33 and ver330, as index (block 1)',
  '7. CONTROL: pp-profile --target-compiler 37 still beats the ProjectVersion');

procedure WriteProject(pFx: TC4Fx; const pName, pPv: string);
begin
  pFx.Put(pName + '\u' + pName + '.pas', TT5.L(['unit u' + pName + ';', '', 'interface', '', '{$IFDEF VER330}', 'procedure RioOnly;', '{$ENDIF}', '{$IFDEF VER370}', 'procedure FlorenceOnly;', '{$ENDIF}', '', 'implementation', '', 'end.']));
  pFx.Put(pName + '\' + pName + '.dpr', TT5.L(['program ' + pName + ';', '', 'uses', '  u' + pName + ' in ''u' + pName + '.pas'';', '', 'begin', 'end.']));
  var Head: TArray<string>:= ['<?xml version="1.0" encoding="utf-8"?>', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">', '    <PropertyGroup>', '        <MainSource>' + pName + '.dpr</MainSource>'];
  if pPv <> '' then
    Head:= Head + ['        <ProjectVersion>' + pPv + '</ProjectVersion>'];
  Head:= Head + ['        <Platform>Win64</Platform>', '        <Config Condition="''$(Config)''==''''">Debug</Config>', '    </PropertyGroup>', '    <ItemGroup>',
    '        <DelphiCompile Include="' + pName + '.dpr">', '            <MainSource>MainSource</MainSource>', '        </DelphiCompile>', '        <DCCReference Include="u' + pName + '.pas"/>', '    </ItemGroup>', '</Project>'];
  pFx.Put(pName + '\' + pName + '.dproj', TT5.L(Head));
end;

function Has(pFx: TC4Fx; const pDb, pName: string): Boolean;
begin
  Result:= TT5.Code(pFx, ['query', '--name', pName, '--db', pDb, '--exact']) = 0;
end;

function Pp(pFx: TC4Fx; const pArgs: array of string): TArray<string>;
begin
  Result:= nil;
  for var L: string in TT5.Both(pFx, pArgs).Replace(#13, '').Split([#10]) do
    Result:= Result + [Trim(L)];
end;

type
  TAllRes = record
    Ok: Boolean;
    Said: string; { exit code and output }
    RioR, RioF, FloR, FloF, BareR, BareF: Boolean;
  end;

function RunAll(pFx: TC4Fx; const pCfg: string; const pExtra: array of string): TAllRes;
begin
  var Out: string:= pFx.P('out');
  if System.IOUtils.TDirectory.Exists(Out) then
    System.IOUtils.TDirectory.Delete(Out, True);
  var A: TArray<string>:= ['index', '--all', '--config', pCfg, '--rebuild'];
  for var X: string in pExtra do
    A:= A + [X];
  var R: TDLProcResult:= TT3.Go(pFx, A, False);
  Result.Ok:= R.ExitCode = 0;
  Result.Said:= Format('exit %d: %s', [R.ExitCode, R.Both]);
  Result.RioR:= Has(pFx, Out + '\rio.sqlite', 'RioOnly');
  Result.RioF:= Has(pFx, Out + '\rio.sqlite', 'FlorenceOnly');
  Result.FloR:= Has(pFx, Out + '\flo.sqlite', 'RioOnly');
  Result.FloF:= Has(pFx, Out + '\flo.sqlite', 'FlorenceOnly');
  Result.BareR:= Has(pFx, Out + '\bare.sqlite', 'RioOnly');
  Result.BareF:= Has(pFx, Out + '\bare.sqlite', 'FlorenceOnly');
end;


/// <summary>Records one runner check by its short key (the position in KEYS names the full id).</summary>
procedure TDLT4e5IndexAllProjectVersionTest.Chk(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(CHECKS[IndexStr(pKey, KEYS)], pOk, pDetail);
end;

procedure TDLT4e5IndexAllProjectVersionTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e5allpv');
  var SavedBds: string:= GetEnvironmentVariable('BDS');
  try
    try
      SetEnvironmentVariable('BDS', 'C:\FakeEmbarcadero\Studio\37.0');  // dl:ok hardcoded-absolute-path@27fe -- REVIEWED 2026-12-08 DTEST4E-LINT: fixture text or tool location that mirrors the runner; guarded by an existence check, never written
      WriteProject(Fx, 'Rio', '18.8');
      WriteProject(Fx, 'Flo', '20.4');
      WriteProject(Fx, 'Bare', '');
      WriteProject(Fx, 'Flo5', '20.5');
      var Cfg: string:= Fx.P('manifest.drag-lint.json');
      Fx.Put('manifest.drag-lint.json', TT5.L(['{', '  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 2 },', '  "indexes": {', '    "outDir": "out",', '    "sections": [',
        '      { "name": "Rio",  "db": "rio.sqlite",  "include": ["Rio/Rio.dproj"] },', '      { "name": "Flo",  "db": "flo.sqlite",  "include": ["Flo/Flo.dproj"] },',
        '      { "name": "Bare", "db": "bare.sqlite", "include": ["Bare/Bare.dproj"] }', '    ]', '  }', '}']));
      var Db1: string:= Fx.P('p1.sqlite');
      Chk('B1A', TT5.Code(Fx, ['index', Fx.P('Rio'), '--project', Fx.P('Rio\Rio.dproj'), '--db', Db1, '--quiet']) = 0);
      Chk('B1B', Has(Fx, Db1, 'RioOnly'));
      Chk('B1C', not Has(Fx, Db1, 'FlorenceOnly'));
      for var Jobs: string in ['1', '2'] do
      begin
        var P: string:= 'J' + Jobs;
        var R: TAllRes:= RunAll(Fx, Cfg, ['--jobs', Jobs]);
        Chk(P + 'A', R.Ok, R.Said);
        Chk(P + 'B', R.RioR and not R.RioF, R.Said);
        Chk(P + 'C', R.FloF and not R.FloR, R.Said);
        Chk(P + 'D', R.BareF and not R.BareR, R.Said);
        var T: TAllRes:= RunAll(Fx, Cfg, ['--jobs', Jobs, '--target-compiler', '10.3']);
        Chk(P + 'E', T.Ok, T.Said);
        Chk(P + 'F', T.FloR and not T.FloF, T.Said);
        Chk(P + 'G', T.BareR and not T.BareF, T.Said);
      end;
      SetEnvironmentVariable('BDS', 'C:\FakeEmbarcadero\Studio\23.0');  // dl:ok hardcoded-absolute-path@1a0c -- REVIEWED 2026-12-08 DTEST4E-LINT: fixture text or tool location that mirrors the runner; guarded by an existence check, never written
      var Db6: string:= Fx.P('p6.sqlite');
      Chk('B6A', TT5.Code(Fx, ['index', Fx.P('Flo5'), '--project', Fx.P('Flo5\Flo5.dproj'), '--db', Db6, '--quiet']) = 0);
      Chk('B6B', Has(Fx, Db6, 'FlorenceOnly') and not Has(Fx, Db6, 'RioOnly'));
      var Pp6: TArray<string>:= Pp(Fx, ['pp-profile', '--dproj', Fx.P('Flo5\Flo5.dproj')]);
      Chk('B6C', TT5.Has(Pp6, 'compilerversion=37') and TT5.Has(Pp6, 'ver370'));
      SetEnvironmentVariable('BDS', 'C:\FakeEmbarcadero\Studio\37.0');  // dl:ok hardcoded-absolute-path@27fe -- REVIEWED 2026-12-08 DTEST4E-LINT: fixture text or tool location that mirrors the runner; guarded by an existence check, never written
      var Pp7: TArray<string>:= Pp(Fx, ['pp-profile', '--dproj', Fx.P('Rio\Rio.dproj')]);
      Chk('B7A', TT5.Has(Pp7, 'compilerversion=33') and TT5.Has(Pp7, 'ver330') and not TT5.Has(Pp7, 'ver370'));
      var Pp7B: TArray<string>:= Pp(Fx, ['pp-profile', '--dproj', Fx.P('Rio\Rio.dproj'), '--target-compiler', '37']);
      Chk('B7B', TT5.Has(Pp7B, 'compilerversion=37'));
    finally
      SetEnvironmentVariable('BDS', (if SavedBds = '' then nil else PChar(SavedBds)));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e5IndexAllProjectVersionTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e5IndexAllProjectVersionTest.T1IndexAllProjectVersionCheck(const pId: string);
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
  TC4Registry.Add('T1IndexAllProjectVersionCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e5IndexAllProjectVersionTest);

end.
