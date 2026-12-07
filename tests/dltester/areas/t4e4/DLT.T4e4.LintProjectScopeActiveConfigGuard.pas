unit DLT.T4e4.LintProjectScopeActiveConfigGuard;

/// <summary>Twin of run_lint_project_scope_active_config_guard.ps1: the SCOPE of a `lint-all --project X.dproj` run (which units are linted) follows X's ACTIVE build config (Debug defines MYFEATURE, Release none), the same config its defines follow, and --build-config overrides the marker for scope and defines together.</summary>
/// <remarks>10 runner checks -> 10 tests, 1:1 (a x2, b, c x3, d x2, e x2). Each unit holds one magic literal, so a unit in scope yields a magic-literal finding; the DB is a FOLDER index, so every unit is indexed and only the lint scope decides. The runner's exe-hint prologue (a FATAL hint when the index produced no DB) is not a Check. The engine is a SPAWNED engine (TT3.Go); the fixture lives in a TDLWorkDir folder. Category t4e4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_project_scope_active_config_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e4')]
  TDLT4e4LintProjectScopeActiveConfigGuardTest = class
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
    procedure T1LintProjectScopeActiveConfigGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  DLT.T3s1.Common,
  DLT.T4e4.Common,
  System.Classes;

const
  KEYS: array[0..9] of string = (
  'a1',
  'a2',
  'b',
  'c1',
  'c2',
  'c3',
  'd1',
  'd2',
  'e1',
  'e2');
  CHECKS: array[0..9] of string = (
  'a Debug: uDebugOnly in scope',
  'a Debug: uReleaseOnly out of scope',
  'b Debug: uCommon in scope (control)',
  'c Release: uReleaseOnly in scope',
  'c Release: uDebugOnly out of scope',
  'c Release: uCommon in scope',
  'd marker Release + --build-config Debug: uDebugOnly in scope',
  'd marker Release + --build-config Debug: uReleaseOnly out of scope',
  'e marker Debug + --build-config Release: uReleaseOnly in scope',
  'e marker Debug + --build-config Release: uDebugOnly out of scope');

const
  LIT_COMMON = 48611;
  LIT_DEBUG = 48622;
  LIT_RELEASE = 48633;

/// <summary>The runner's New-Dproj: a .dproj whose Config marker is pMarker; Debug defines MYFEATURE, Release none.</summary>
function NewDproj(const pMarker: string): string;
begin
  Result:= TT4.L([
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">',
    '    <PropertyGroup>',
    '        <ProjectGuid>{22222222-3333-4444-5555-666666666666}</ProjectGuid>',
    '        <Config Condition="~$(Config)~==~~">' + pMarker + '</Config>',
    '        <Platform Condition="~$(Platform)~==~~">Win64</Platform>',
    '        <MainSource>App.dpr</MainSource>',
    '    </PropertyGroup>',
    '    <PropertyGroup Condition="~$(Config)~==~Base~ or ~$(Base)~!=~~">',
    '    </PropertyGroup>',
    '    <PropertyGroup Condition="~$(Config)~==~Debug~ or ~$(Cfg_1)~!=~~">',
    '        <CfgParent>Base</CfgParent>',
    '    </PropertyGroup>',
    '    <PropertyGroup Condition="~$(Config)~==~Release~ or ~$(Cfg_2)~!=~~">',
    '        <CfgParent>Base</CfgParent>',
    '    </PropertyGroup>',
    '    <PropertyGroup Condition="~$(Base)~!=~~">',
    '    </PropertyGroup>',
    '    <PropertyGroup Condition="~$(Cfg_1)~!=~~">',
    '        <DCC_Define>MYFEATURE;$(DCC_Define)</DCC_Define>',
    '    </PropertyGroup>',
    '    <PropertyGroup Condition="~$(Cfg_2)~!=~~">',
    '    </PropertyGroup>',
    '</Project>']).Replace('~', '''');
end;

/// <summary>The runner's New-Unit: one function holding the magic literal.</summary>
procedure NewUnit(pFx: TC4Fx; const pName: string; pLiteral: Integer);
begin
  pFx.Put('proj\' + pName + '.pas', TT4.L(['unit ' + pName + ';', 'interface', 'function Get' + pName + ': Integer;', 'implementation',
    'function Get' + pName + ': Integer;', 'begin', '  Result:= ' + IntToStr(pLiteral) + ';', 'end;', 'end.']));
end;

/// <summary>The runner's ScopedUnits: the units a --project lint-all run reports magic-literal findings for.</summary>
function ScopedUnits(pFx: TC4Fx; const pDproj, pDb: string; const pExtra: TArray<string>): string;
begin
  var Args: TArray<string>:= ['lint-all', '--db', pDb, '--project', pDproj];
  Args:= Args + pExtra;
  Args:= Args + ['--enable', 'magic-literal', '--json'];
  var O: string:= TT3.Go(pFx, Args).StdOut;
  var J: TJSONValue:= TT4.Json(O, True);
  var Names: TStringList:= TStringList.Create;
  try
    Names.Sorted:= True;
    Names.Duplicates:= dupIgnore;
    if J is TJSONArray then
      for var E: TJSONValue in TJSONArray(J) do
        if SameText(C4Str(E, 'rule'), 'magic-literal') then
          Names.Add(TPath.GetFileNameWithoutExtension(C4Str(E, 'file_path')));
    Result:= ',' + string.Join(',', Names.ToStringArray) + ',';
  finally
    Names.Free;
    J.Free;
  end;
end;

function InScope(const pUnits, pUnit: string): Boolean;
begin
  Result:= ContainsText(pUnits, ',' + pUnit + ',');
end;

/// <summary>Records one runner check by its short key (the position in KEYS names the full id).</summary>
procedure TDLT4e4LintProjectScopeActiveConfigGuardTest.Chk(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(CHECKS[IndexStr(pKey, KEYS)], pOk, pDetail);
end;

procedure TDLT4e4LintProjectScopeActiveConfigGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e4lintprojectscopeactiveconfigguard');
  try
    Fx.Put('proj\App.dproj', NewDproj('Debug'));
    Fx.Put('proj\App.dpr', TT4.L(['program App;', 'uses', '  uCommon in ''uCommon.pas''', '  {$IFDEF MYFEATURE}, uDebugOnly in ''uDebugOnly.pas''{$ENDIF}',
      '  {$IFNDEF MYFEATURE}, uReleaseOnly in ''uReleaseOnly.pas''{$ENDIF};', 'begin', 'end.']));
    NewUnit(Fx, 'uCommon', LIT_COMMON);
    NewUnit(Fx, 'uDebugOnly', LIT_DEBUG);
    NewUnit(Fx, 'uReleaseOnly', LIT_RELEASE);
    var Dproj: string:= Fx.P('proj\App.dproj');
    var Db: string:= Fx.P('db\App.sqlite');
    TDirectory.CreateDirectory(Fx.P('db'));
    // FOLDER index: every unit is in the DB, whatever the config.
    TT3.Go(Fx, ['index', Fx.P('proj'), '--db', Db]);

    var U: string:= ScopedUnits(Fx, Dproj, Db, []);
    Chk('a1', InScope(U, 'uDebugOnly'), 'units=' + U);
    Chk('a2', not InScope(U, 'uReleaseOnly'), 'units=' + U);
    Chk('b', InScope(U, 'uCommon'), 'units=' + U);

    Fx.Put('proj\App.dproj', NewDproj('Release'));
    U:= ScopedUnits(Fx, Dproj, Db, []);
    Chk('c1', InScope(U, 'uReleaseOnly'), 'units=' + U);
    Chk('c2', not InScope(U, 'uDebugOnly'), 'units=' + U);
    Chk('c3', InScope(U, 'uCommon'), 'units=' + U);

    // marker is Release now; --build-config Debug must flip the scope to the Debug build.
    U:= ScopedUnits(Fx, Dproj, Db, ['--build-config', 'Debug']);
    Chk('d1', InScope(U, 'uDebugOnly'), 'units=' + U);
    Chk('d2', not InScope(U, 'uReleaseOnly'), 'units=' + U);
    // and the reverse: marker Debug, --build-config Release.
    Fx.Put('proj\App.dproj', NewDproj('Debug'));
    U:= ScopedUnits(Fx, Dproj, Db, ['--build-config', 'Release']);
    Chk('e1', InScope(U, 'uReleaseOnly'), 'units=' + U);
    Chk('e2', not InScope(U, 'uDebugOnly'), 'units=' + U);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e4LintProjectScopeActiveConfigGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e4LintProjectScopeActiveConfigGuardTest.T1LintProjectScopeActiveConfigGuardCheck(const pId: string);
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
  TC4Registry.Add('T1LintProjectScopeActiveConfigGuardCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e4LintProjectScopeActiveConfigGuardTest);

end.