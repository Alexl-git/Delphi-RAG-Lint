unit DLT.T4e5.PlatformDivergentDefine;

/// <summary>Twin of run_platform_divergent_define.ps1: platform-divergent-define: a conditional symbol defined for one platform group only (Base_Win32) and tested by the unit is flagged once per symbol at the IFDEF; replace / custom-config shapes fire; seven negative controls and lint-all stay right.</summary>
/// <remarks>16 runner checks -> 16 tests, 1:1 (one test per Check of the runner, ids in the runner's order). Seven fixture projects (P.dproj with Base / Base_Win32 / Cfg_n_WinXX DCC_Define groups, P.dpr, U.pas) are written into scratch sub folders; findings are read from `lint ... --json` (stdout only) filtered to the rule; lint-all runs over an index of the RED project in scratch. Scratch is a TDLWorkDir folder; engine calls are spawned processes against the lane engine (DLTESTER_ENGINE_EXE), --db always on scratch. No compiler is started. Category t4e5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_platform_divergent_define.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e5')]
  TDLT4e5PlatformDivergentDefineTest = class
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
    procedure T1PlatformDivergentDefineCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DLT.T3s1.Common,
  DLT.TwinKit,
  DLT.T4e5.Common;

const
  KEYS: array[0..15] of string = (
  'R1',
  'R2',
  'R3',
  'R4',
  'DF',
  'RP',
  'CU',
  'NA',
  'NB',
  'NC',
  'ND',
  'ND2',
  'NE',
  'NF',
  'NG',
  'LA');
  CHECKS: array[0..15] of string = (
  'RED: exactly 1 finding (one per symbol, not one per config)',
  'RED: anchored at the IFDEF, line 7',
  'RED: message names the symbol, Base_Win32 and Win64',
  'RED: severity warning',
  'DEFAULT ON: the rule runs with no --rule',
  'REPLACE: exactly 1 finding for SHARED, naming Debug',
  'CUSTOM: exactly 1 finding for PROF32, naming Profiling and Cfg_3_Win32',
  '(a) same define in both platform groups: 0',
  '(b) define moved to Base: 0',
  '(c) divergent but never tested (the RED project minus its IFDEF): 0',
  '(d) divergent, tested, but the unit DEFINEs it: 0',
  '(d2) divergent, tested, but the unit UNDEFs it: 0',
  '(e) symbol in platform_divergent_allow (case-insensitive): 0',
  '(f) no .dproj passed (the RED unit): 0',
  '(g) a compiler built-in (CPUX86) in one platform group: 0',
  'lint-all: exactly 1 finding, in U.pas line 7');

const  // dl:ok consecutive-declaration-section@f75c -- REVIEWED 2026-12-08 DTEST4E-LINT: test unit: const/type blocks grouped per runner scenario
  RULE = 'platform-divergent-define';
  ALIASES: array[0..11] of string = ('Base', 'Base_Win32', 'Base_Win64', 'Cfg_1', 'Cfg_1_Win32', 'Cfg_1_Win64', 'Cfg_2', 'Cfg_2_Win32', 'Cfg_2_Win64', 'Cfg_3', 'Cfg_3_Win32', 'Cfg_3_Win64');
  SELECTORS: array[0..5] of string = (
    '    <PropertyGroup Condition="''$(Config)''==''Base'' or ''$(Base)''!=''''"><Base>true</Base></PropertyGroup>',
    '    <PropertyGroup Condition="(''$(Platform)''==''Win32'' and ''$(Base)''==''true'') or ''$(Base_Win32)''!=''''"><Base_Win32>true</Base_Win32><CfgParent>Base</CfgParent><Base>true</Base></PropertyGroup>',
    '    <PropertyGroup Condition="(''$(Platform)''==''Win64'' and ''$(Base)''==''true'') or ''$(Base_Win64)''!=''''"><Base_Win64>true</Base_Win64><CfgParent>Base</CfgParent><Base>true</Base></PropertyGroup>',
    '    <PropertyGroup Condition="''$(Config)''==''Debug'' or ''$(Cfg_1)''!=''''"><Cfg_1>true</Cfg_1><CfgParent>Base</CfgParent><Base>true</Base></PropertyGroup>',
    '    <PropertyGroup Condition="''$(Config)''==''Release'' or ''$(Cfg_2)''!=''''"><Cfg_2>true</Cfg_2><CfgParent>Base</CfgParent><Base>true</Base></PropertyGroup>',
    '    <PropertyGroup Condition="''$(Config)''==''Profiling'' or ''$(Cfg_3)''!=''''"><Cfg_3>true</Cfg_3><CfgParent>Cfg_2</CfgParent><Cfg_2>true</Cfg_2><Base>true</Base></PropertyGroup>');

/// <summary>The runner's New-Dproj: the config-selector groups plus one DCC_Define group per given alias (pairs alias, value).</summary>
function NewDproj(const pDefs: array of string): string;
begin
  Result:= '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">' + #10 + '    <PropertyGroup><MainSource>P.dpr</MainSource></PropertyGroup>' + #10;
  for var S: string in SELECTORS do
    Result:= Result + S + #10;
  for var A: string in ALIASES do
    for var K: Integer:= 0 to (Length(pDefs) div 2) - 1 do
      if SameText(pDefs[K * 2], A) then
        Result:= Result + '    <PropertyGroup Condition="''$(' + A + ')''!=''''"><DCC_Define>' + pDefs[K * 2 + 1] + '</DCC_Define></PropertyGroup>' + #10;
  Result:= Result + '    <ItemGroup><DCCReference Include="U.pas"/></ItemGroup>' + #10 +
    '    <ProjectExtensions><BorlandProject><Platforms>' + #10 + '        <Platform value="Win32">True</Platform>' + #10 + '        <Platform value="Win64">True</Platform>' + #10 +
    '    </Platforms></BorlandProject></ProjectExtensions>' + #10 + '</Project>' + #10;
end;

function NewUnit(const pSym: string; const pExtra: string = ''): string;
begin
  Result:= TT5.L(['unit U;', '', 'interface', '', 'implementation', pExtra, '{$IFDEF ' + pSym + '}', '{$ENDIF}',
    '{$IFDEF WIN32} {$ENDIF} {$IFDEF CPUX86} {$ENDIF} {$IF defined(BASEDEF)} {$IFEND}', '', 'end.']);
end;

function NewCase(pFx: TC4Fx; const pName: string; const pDefs: array of string; const pUnit: string; const pConfig: string = ''): string;
begin
  Result:= pName;
  pFx.Put(pName + '\P.dproj', NewDproj(pDefs));
  pFx.Put(pName + '\P.dpr', TT5.L(['program P;', '', 'uses', '  U in ''U.pas'';', '', 'begin', 'end.']));
  pFx.Put(pName + '\U.pas', pUnit);
  if pConfig <> '' then
    pFx.Put(pName + '\drag-lint-lint.json', pConfig);
end;

function Fnd(pFx: TC4Fx; const pArgs: array of string): TArray<TTwinFind>;
begin
  Result:= nil;
  for var F: TTwinFind in TT3.Finds(pFx, pArgs) do
    if F.Rule = RULE then
      Result:= Result + [F];
end;

function LintCase(pFx: TC4Fx; const pCase: string; pNoRule, pNoProject: Boolean): TArray<TTwinFind>;  // dl:ok boolean-flag-parameter@c938 -- REVIEWED 2026-12-08 DTEST4E-LINT: test helper: the flag selects the runner scenario variant, a two-case enum would add nothing
begin
  var A: TArray<string>:= ['lint', pFx.P(pCase + '\U.pas')];
  if not pNoProject then
    A:= A + ['--project', pFx.P(pCase + '\P.dproj')];
  if not pNoRule then
    A:= A + ['--rule', RULE];
  Result:= Fnd(pFx, A);
end;


/// <summary>Records one runner check by its short key (the position in KEYS names the full id).</summary>
procedure TDLT4e5PlatformDivergentDefineTest.Chk(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(CHECKS[IndexStr(pKey, KEYS)], pOk, pDetail);
end;

procedure TDLT4e5PlatformDivergentDefineTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e5platdiv');
  try
    var Base: string:= 'BASEDEF;$(DCC_Define)';
    var Red: string:= NewCase(Fx, 'red', ['Base', Base, 'Base_Win32', 'EUREKALOG;$(DCC_Define)', 'Cfg_1', 'DEBUG;$(DCC_Define)'], NewUnit('EUREKALOG'));
    var F: TArray<TTwinFind>:= LintCase(Fx, Red, False, False);
    Chk('R1', Length(F) = 1, 'count=' + IntToStr(Length(F)));
    Chk('R2', (Length(F) >= 1) and (F[0].Line = 7));  // dl:ok magic-literal@99c3 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    Chk('R3', (Length(F) >= 1) and C4Rx(F[0].Msg, 'EUREKALOG') and C4Rx(F[0].Msg, 'Base_Win32') and C4Rx(F[0].Msg, 'Win64'));
    Chk('R4', (Length(F) >= 1) and (F[0].Severity = 'warning'));
    Chk('DF', Length(LintCase(Fx, Red, True, False)) = 1);
    var Rep: string:= NewCase(Fx, 'replace', ['Base', 'SHARED;BASEDEF;$(DCC_Define)', 'Cfg_1', 'DEBUG;$(DCC_Define)', 'Cfg_1_Win64', 'DEBUG;BASEDEF'], NewUnit('SHARED'));
    F:= LintCase(Fx, Rep, False, False);
    Chk('RP', (Length(F) = 1) and C4Rx(F[0].Msg, 'SHARED') and C4Rx(F[0].Msg, 'Debug'), 'count=' + IntToStr(Length(F)));
    var Cus: string:= NewCase(Fx, 'custom', ['Base', Base, 'Cfg_3_Win32', 'PROF32;$(DCC_Define)'], NewUnit('PROF32'));
    F:= LintCase(Fx, Cus, False, False);
    Chk('CU', (Length(F) = 1) and C4Rx(F[0].Msg, 'Profiling') and C4Rx(F[0].Msg, 'Cfg_3_Win32'), 'count=' + IntToStr(Length(F)));
    var N: string:= NewCase(Fx, 'both', ['Base', Base, 'Base_Win32', 'EUREKALOG;$(DCC_Define)', 'Base_Win64', 'EUREKALOG;$(DCC_Define)'], NewUnit('EUREKALOG'));
    Chk('NA', Length(LintCase(Fx, N, False, False)) = 0);
    N:= NewCase(Fx, 'tobase', ['Base', 'EUREKALOG;BASEDEF;$(DCC_Define)'], NewUnit('EUREKALOG'));
    Chk('NB', Length(LintCase(Fx, N, False, False)) = 0);
    N:= NewCase(Fx, 'untested', ['Base', Base, 'Base_Win32', 'EUREKALOG;$(DCC_Define)'], NewUnit('OTHER'));
    Chk('NC', Length(LintCase(Fx, N, False, False)) = 0);
    N:= NewCase(Fx, 'defined', ['Base', Base, 'Base_Win32', 'EUREKALOG;$(DCC_Define)'], NewUnit('EUREKALOG', '{$DEFINE EUREKALOG}'));
    Chk('ND', Length(LintCase(Fx, N, False, False)) = 0);
    N:= NewCase(Fx, 'undefd', ['Base', Base, 'Base_Win32', 'EUREKALOG;$(DCC_Define)'], NewUnit('EUREKALOG', '{$UNDEF EUREKALOG}'));
    Chk('ND2', Length(LintCase(Fx, N, False, False)) = 0);
    N:= NewCase(Fx, 'allowed', ['Base', Base, 'Base_Win32', 'EUREKALOG;$(DCC_Define)'], NewUnit('EUREKALOG'), '{ "platform_divergent_allow": ["EurekaLog"] }');
    Chk('NE', Length(LintCase(Fx, N, False, False)) = 0);
    Chk('NF', Length(LintCase(Fx, Red, False, True)) = 0);
    N:= NewCase(Fx, 'builtin', ['Base', Base, 'Base_Win32', 'CPUX86;$(DCC_Define)'], NewUnit('CPUX86'));
    Chk('NG', Length(LintCase(Fx, N, False, False)) = 0);
    var Db: string:= Fx.P('red\p.sqlite');
    TT5.Both(Fx, ['index', '--project', Fx.P('red\P.dproj'), '--db', Db]);
    var La: TArray<TTwinFind>:= Fnd(Fx, ['lint-all', '--db', Db, '--project', Fx.P('red\P.dproj'), '--rule', RULE]);
    Chk('LA', (Length(La) = 1) and SameText(La[0].FileName, 'U.pas') and (La[0].Line = 7), 'count=' + IntToStr(Length(La)));  // dl:ok magic-literal@5e7c -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e5PlatformDivergentDefineTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e5PlatformDivergentDefineTest.T1PlatformDivergentDefineCheck(const pId: string);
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

// Rule-fixture positive control (run_rule_fixture_positive_control.ps1 OwnRunner map): this twin owns the fixtures of these rules since its PS runner run_platform_divergent_define.ps1 was retired (1.71 POSCTLRETIRE).
// positive-control: platform-divergent-define

initialization
  TC4Registry.Add('T1PlatformDivergentDefineCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e5PlatformDivergentDefineTest);

end.
