unit DLT.T4e5.IfdefUndefinedSymbol;

/// <summary>Twin of run_ifdef_undefined_symbol.ps1: ifdef-undefined-symbol: a conditional symbol tested but defined nowhere (not by the project, a .inc, the unit, the compiler or the allow-list) is flagged; four typos fire, sixteen legitimate symbols stay silent, the allow-list and DEBUG controls are live, no project means no findings, lint-all agrees.</summary>
/// <remarks>28 runner checks -> 28 tests, 1:1 (one test per Check of the runner, ids in the runner's order). The fixture (U.pas, defs.inc, P.dpr, P.dproj, drag-lint-lint.json with ifdef_allow) is written into scratch; the no-allow control lives in its own sibling scratch folder (so the allow-list file is not found by walking up); findings come from `lint ... --json` / `lint-all ... --json` stdout, filtered to the rule. Scratch is a TDLWorkDir folder; engine calls are spawned processes against the lane engine (DLTESTER_ENGINE_EXE), --db always on scratch. No compiler is started. Category t4e5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_ifdef_undefined_symbol.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e5')]
  TDLT4e5IfdefUndefinedSymbolTest = class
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
    procedure T1IfdefUndefinedSymbolCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  DLT.T3s1.Common,
  DLT.TwinKit,
  DLT.T4e5.Common;

const
  KEYS: array[0..27] of string = (
  'P1',
  'P2',
  'P3',
  'P4',
  'P5',
  'N0',
  'N1',
  'N2',
  'N3',
  'N4',
  'N5',
  'N6',
  'N7',
  'N8',
  'N9',
  'N10',
  'N11',
  'N12',
  'N13',
  'N14',
  'N15',
  'N16',
  'K1',
  'K2',
  'K3',
  'G1',
  'L1',
  'L2');
  CHECKS: array[0..27] of string = (
  'POSITIVE: {$IFDEF EUREKALGO} fires on line 11',
  'POSITIVE: the typo message suggests EUREKALOG (edit distance 2)',
  'POSITIVE: {$IF defined(NOPE)} fires on line 13',
  'POSITIVE: not Defined(TYPOO) fires (mixed-case defined)',
  'POSITIVE: {$ELSEIF defined(ELSEIFTYPO)} fires on line 33',
  'NEGATIVE: exactly 4 findings -- every legitimate definition is silent',
  'NEGATIVE: ONLYBASE64 is not reported',
  'NEGATIVE: OnlyCfg2W32 is not reported',
  'NEGATIVE: LOCALDEF is not reported',
  'NEGATIVE: LATERDEF is not reported',
  'NEGATIVE: INCDEF is not reported',
  'NEGATIVE: DEBUG is not reported',
  'NEGATIVE: WIN32 is not reported',
  'NEGATIVE: WIN64 is not reported',
  'NEGATIVE: VER370 is not reported',
  'NEGATIVE: VER150 is not reported',
  'NEGATIVE: MSWINDOWS is not reported',
  'NEGATIVE: CPUX64 is not reported',
  'NEGATIVE: CONSOLE is not reported',
  'NEGATIVE: THIRDPARTY_VER7 is not reported',
  'NEGATIVE: BASEDEF is not reported',
  'NEGATIVE: INCOMMENT is not reported',
  'CONTROL: without ifdef_allow, THIRDPARTY_VER7 fires',
  'CONTROL: without DEBUG in the .dproj, DEBUG fires (it is not compiler-predefined)',
  'CONTROL: exactly 6 findings (the 4 typos + those two)',
  'NO PROJECT: 0 findings (EUREKALGO would fire if the gate were missing)',
  'lint-all: exactly 4 findings, all in U.pas',
  'NEGATIVE: {$IFDEF EUREKALOG} in the .dpr (Base_Win32/Base_Win64 only) is silent');

const  // dl:ok consecutive-declaration-section@f75c -- REVIEWED 2026-12-08 DTEST4E-LINT: test unit: const/type blocks grouped per runner scenario
  RULE = 'ifdef-undefined-symbol';
  NEGS: array[0..15] of string = ('ONLYBASE64', 'OnlyCfg2W32', 'LOCALDEF', 'LATERDEF', 'INCDEF', 'DEBUG', 'WIN32', 'WIN64', 'VER370', 'VER150', 'MSWINDOWS', 'CPUX64', 'CONSOLE', 'THIRDPARTY_VER7', 'BASEDEF', 'INCOMMENT');

function UnitBody: string;
begin
  Result:= TT5.L(['unit U;', '', 'interface', '', 'implementation', '', '{$DEFINE LOCALDEF}', '{$I defs.inc}', '{$I+}', '', '{$IFDEF EUREKALGO}', '{$ENDIF}', '{$IF defined(NOPE)}', '{$IFEND}',
    '{$IFNDEF ONLYBASE64}', '{$ENDIF}', '{$IFDEF OnlyCfg2W32}', '{$ENDIF}', '{$IFDEF LOCALDEF}', '{$ENDIF}', '{$IFDEF LATERDEF}', '{$ENDIF}', '{$IFDEF INCDEF}', '{$ENDIF}', '{$IFDEF DEBUG}', '{$ENDIF}',
    '{$IFDEF WIN32} {$ENDIF} {$IFDEF WIN64} {$ENDIF} {$IFDEF VER370} {$ENDIF}', '{$IFDEF VER150} {$ENDIF} {$IFDEF MSWINDOWS} {$ENDIF} {$IFDEF CPUX64} {$ENDIF}', '{$IFDEF CONSOLE} {$ENDIF}',
    '{$IFDEF THIRDPARTY_VER7}', '{$ENDIF}', '{$IF defined(BASEDEF) and not Defined(TYPOO)}', '{$ELSEIF defined(ELSEIFTYPO)}', '{$IFEND}', '// {$IFDEF INCOMMENT} is not a directive', '{$DEFINE LATERDEF}', '', 'end.']);
end;

function DprojText: string;
begin
  Result:= TT5.L(['<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">', '    <PropertyGroup>', '        <MainSource>P.dpr</MainSource>', '        <Config Condition="''$(Config)''==''''">Debug</Config>',
    '        <Platform Condition="''$(Platform)''==''''">Win32</Platform>', '    </PropertyGroup>', '    <PropertyGroup Condition="''$(Config)''==''Base'' or ''$(Base)''!=''''">', '        <Base>true</Base>', '    </PropertyGroup>',
    '    <PropertyGroup Condition="''$(Base)''!=''''">', '        <DCC_Define>BASEDEF;$(DCC_Define)</DCC_Define>', '    </PropertyGroup>', '    <PropertyGroup Condition="''$(Base_Win32)''!=''''">',
    '        <DCC_Define>EUREKALOG;$(DCC_Define)</DCC_Define>', '    </PropertyGroup>', '    <PropertyGroup Condition="''$(Base_Win64)''!=''''">', '        <DCC_Define>ONLYBASE64;EUREKALOG;$(DCC_Define)</DCC_Define>', '    </PropertyGroup>',
    '    <PropertyGroup Condition="''$(Cfg_1)''!=''''">', '        <DCC_Define>DEBUG;$(DCC_Define)</DCC_Define>', '    </PropertyGroup>', '    <PropertyGroup Condition="''$(Cfg_2)''!=''''">', '        <DCC_Define>RELEASE;$(DCC_Define)</DCC_Define>', '    </PropertyGroup>',
    '    <PropertyGroup Condition="''$(Cfg_2_Win32)''!=''''">', '        <DCC_Define>ONLYCFG2W32;$(DCC_Define)</DCC_Define>', '    </PropertyGroup>', '    <ItemGroup>', '        <DCCReference Include="U.pas"/>', '    </ItemGroup>', '</Project>']);
end;

function Fnd(pFx: TC4Fx; const pArgs: array of string): TArray<TTwinFind>;
begin
  Result:= nil;
  for var F: TTwinFind in TT3.Finds(pFx, pArgs) do
    if F.Rule = RULE then
      Result:= Result + [F];
end;

function MsgsOf(const pF: TArray<TTwinFind>): string;
begin
  Result:= '';
  for var X: TTwinFind in pF do
    Result:= Result + IntToStr(X.Line) + '|' + X.Msg + #10;
end;


/// <summary>Records one runner check by its short key (the position in KEYS names the full id).</summary>
procedure TDLT4e5IfdefUndefinedSymbolTest.Chk(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(CHECKS[IndexStr(pKey, KEYS)], pOk, pDetail);
end;

procedure TDLT4e5IfdefUndefinedSymbolTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e5ifdefundef');
  var Fx2: TC4Fx:= TC4Fx.Create('t4e5ifdefundefna');
  try
    Fx.Put('U.pas', UnitBody);
    Fx.Put('noproj\U.pas', UnitBody);
    Fx.Put('defs.inc', '{$DEFINE INCDEF}' + #10);
    Fx.Put('noproj\defs.inc', '{$DEFINE INCDEF}' + #10);
    Fx.Put('P.dpr', TT5.L(['program P;', '', 'uses', '  U in ''U.pas'';', '', 'begin', '{$IFDEF EUREKALOG}', '{$ENDIF}', 'end.']));
    Fx.Put('P.dproj', DprojText);
    Fx.Put('drag-lint-lint.json', '{ "ifdef_allow": ["ThirdParty_Ver7"] }' + #10);
    var Proj: string:= Fx.P('P.dproj');
    var F: TArray<TTwinFind>:= Fnd(Fx, ['lint', Fx.P('U.pas'), '--project', Proj, '--rule', RULE]);
    var Msgs: string:= MsgsOf(F);
    Chk('P1', C4Rx(Msgs, '(?m)^11\|.*EUREKALGO'), Msgs);
    Chk('P2', C4Rx(Msgs, 'EUREKALGO[^\n]*EUREKALOG'), Msgs);
    Chk('P3', C4Rx(Msgs, '(?m)^13\|.*NOPE'), Msgs);
    Chk('P4', C4Rx(Msgs, '(?m)^32\|.*TYPOO'), Msgs);
    Chk('P5', C4Rx(Msgs, '(?m)^33\|.*ELSEIFTYPO'), Msgs);
    Chk('N0', Length(F) = 4, 'count=' + IntToStr(Length(F)));  // dl:ok magic-literal@073c -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    for var K: Integer:= 0 to High(NEGS) do
      Chk('N' + IntToStr(K + 1), not C4Rx(Msgs, '\b' + NEGS[K] + '\b'));
    Fx2.Put('U.pas', UnitBody);
    Fx2.Put('defs.inc', '{$DEFINE INCDEF}' + #10);
    Fx2.Put('P.dproj', DprojText.Replace('<DCC_Define>DEBUG;', '<DCC_Define>'));
    var Na: TArray<TTwinFind>:= Fnd(Fx2, ['lint', Fx2.P('U.pas'), '--project', Fx2.P('P.dproj'), '--rule', RULE]);
    var NaMsgs: string:= MsgsOf(Na);
    Chk('K1', C4Rx(NaMsgs, '''THIRDPARTY_VER7'''), 'count=' + IntToStr(Length(Na)));
    Chk('K2', C4Rx(NaMsgs, '''DEBUG'''), 'count=' + IntToStr(Length(Na)));
    Chk('K3', Length(Na) = 6, 'count=' + IntToStr(Length(Na)));  // dl:ok magic-literal@d5a9 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    var Np: TArray<TTwinFind>:= Fnd(Fx, ['lint', Fx.P('noproj\U.pas'), '--rule', RULE]);
    Chk('G1', Length(Np) = 0, 'count=' + IntToStr(Length(Np)));
    var Db: string:= Fx.P('p.sqlite');
    TT5.Both(Fx, ['index', '--project', Proj, '--db', Db]);
    var La: TArray<TTwinFind>:= Fnd(Fx, ['lint-all', '--db', Db, '--project', Proj, '--rule', RULE, '--enable', RULE]);
    var Other: Integer:= 0;
    for var X: TTwinFind in La do
      if not SameText(X.FileName, 'U.pas') then
        Inc(Other);
    Chk('L1', (Length(La) = 4) and (Other = 0), 'count=' + IntToStr(Length(La)));  // dl:ok magic-literal@5976 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    var Pd: TArray<TTwinFind>:= Fnd(Fx, ['lint', Fx.P('P.dpr'), '--project', Proj, '--rule', RULE]);
    Chk('L2', Length(Pd) = 0, 'count=' + IntToStr(Length(Pd)));
  finally
    Fx2.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e5IfdefUndefinedSymbolTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e5IfdefUndefinedSymbolTest.T1IfdefUndefinedSymbolCheck(const pId: string);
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

// Rule-fixture positive control (run_rule_fixture_positive_control.ps1 OwnRunner map): this twin owns the fixtures of these rules since its PS runner run_ifdef_undefined_symbol.ps1 was retired (1.71 POSCTLRETIRE).
// positive-control: ifdef-undefined-symbol

initialization
  TC4Registry.Add('T1IfdefUndefinedSymbolCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e5IfdefUndefinedSymbolTest);

end.
