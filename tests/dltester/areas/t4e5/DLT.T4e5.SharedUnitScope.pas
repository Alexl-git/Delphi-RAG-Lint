unit DLT.T4e5.SharedUnitScope;

/// <summary>Twin of run_shared_unit_scope.ps1: SHARED-UNIT-SCOPE (1.41, UNION ruling): a unit compiled into several projects is unused only when NO project that lists it uses it; a stale sibling DB makes the check undecided (withheld and said); a dl:ok on an undecided site is not review-marker-unused.</summary>
/// <remarks>16 runner checks -> 16 tests, 1:1 (one test per Check of the runner, ids in the runner's order). Fixture: shared\Shared.Ctl.pas listed by projects P1 and P2 (separate folders); both are indexed to scratch DBs; the lint-all manifest (drag-lint.json in scratch) names scratch sections only; --rules-dir is the repo rules folder (read only). The runner's `lint-all --output` file goes to scratch. The 2 s sleep before staling P2 is kept. Scratch is a TDLWorkDir folder; engine calls are spawned processes against the lane engine (DLTESTER_ENGINE_EXE), --db always on scratch. No compiler is started. Category t4e5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_shared_unit_scope.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e5')]
  TDLT4e5SharedUnitScopeTest = class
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
    procedure T1SharedUnitScopeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.T3s1.Common,
  DLT.Paths,
  DLT.T4e5.Common;

const
  KEYS: array[0..15] of string = (
  'I1',
  'I2',
  'PRE',
  'U1',
  'U2',
  'U3',
  'U4',
  'U5',
  'U6',
  'U7',
  'S1',
  'S2',
  'S3',
  'D1',
  'D2',
  'D3');
  CHECKS: array[0..15] of string = (
  'index P1.sqlite',
  'index P2.sqlite',
  'precondition: P2 lists the shared unit (one files row, same path)',
  'POSITIVE CONTROL: DeadBeat (dead in both) IS reported',
  'POSITIVE CONTROL: GDead (dead in both) IS reported',
  'Beat (called only in P2) is NOT reported',
  'GLive (written only in P2) is NOT reported',
  'CTextOnly (no ref: named only in a directive of P2) is NOT reported',
  'POSITIVE CONTROL: CTextDead (only a comment of P2 names it) IS reported',
  'fresh siblings: no withheld note (control)',
  'stale listing DB: DeadBeat is NOT reported (cannot prove it dead)',
  'stale listing DB: GDead is NOT reported',
  'stale listing DB: the withheld checks are SAID, naming P2',
  'POSITIVE CONTROL: a marker on a decided/no-finding line IS review-marker-unused',
  'undecided unused-public-symbol marker NOT reported unused',
  'undecided unused-global marker NOT reported unused');

function ReplaceFirst(const pText, pOld, pNew: string): string;
begin
  var K: Integer:= Pos(pOld, pText);
  Result:= (if K = 0 then pText else Copy(pText, 1, K - 1) + pNew + Copy(pText, K + Length(pOld), MaxInt));
end;

procedure WriteProject(pFx: TC4Fx; const pName, pMain: string);
begin
  pFx.Put(pName + '\' + pName + '.dpr', TT5.L(['program ' + pName + ';', '', 'uses', '  Shared.Ctl in ''..\shared\Shared.Ctl.pas'',', '  ' + pMain + ' in ''' + pMain + '.pas'';', '', 'begin', 'end.']));
  pFx.Put(pName + '\' + pName + '.dproj', TT5.L(['<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">', '  <PropertyGroup><MainSource>' + pName + '.dpr</MainSource></PropertyGroup>', '  <ItemGroup>',
    '    <DelphiCompile Include="' + pName + '.dpr"><MainSource>MainSource</MainSource></DelphiCompile>', '    <DCCReference Include="..\shared\Shared.Ctl.pas"/>', '    <DCCReference Include="' + pMain + '.pas"/>', '  </ItemGroup>', '</Project>']));
end;

function LintP1(pFx: TC4Fx; const pDb, pManifest, pExtraRules: string): string;
begin
  var R: string:= TT3.Go(pFx, ['lint-all', '--output', pFx.P('lintall.txt'), '--db', pDb, '--config', pManifest, '--rules-dir', TDLPaths.Repo('rules'), '--enable', pExtraRules, '--quiet']).Both;
  Result:= '';
  for var L: string in R.Replace(#13, '').Split([#10]) do
    if (pExtraRules = 'unused-global') and C4Rx(L, 'unused-public-symbol|unused-global|cross-project') then
      Result:= Result + L + #10
    else if (pExtraRules <> 'unused-global') then
      Result:= Result + L + #10;
end;


/// <summary>Records one runner check by its short key (the position in KEYS names the full id).</summary>
procedure TDLT4e5SharedUnitScopeTest.Chk(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(CHECKS[IndexStr(pKey, KEYS)], pOk, pDetail);
end;

procedure TDLT4e5SharedUnitScopeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e5sharedscope');
  try
    Fx.Put('shared\Shared.Ctl.pas', TT5.L(['unit Shared.Ctl;', '', 'interface', '', 'const', '  CTextOnly = 2;', '  CTextDead = 3;', '', 'var', '  GLive: Integer;', '  GDead: Integer;', '',
      'procedure Beat;', 'procedure DeadBeat;', '', 'implementation', '', 'procedure Beat;', 'begin', 'end;', '', 'procedure DeadBeat;', 'begin', 'end;', '', 'end.']));
    Fx.Put('P1\P1Main.pas', TT5.L(['unit P1Main;', '', 'interface', '', 'procedure RunOne;', '', 'implementation', '', 'uses Shared.Ctl;', '', 'procedure RunOne;', 'begin', 'end;', '', 'end.']));
    Fx.Put('P2\P2Main.pas', TT5.L(['unit P2Main;', '', 'interface', '', 'procedure RunTwo;', '', 'implementation', '', 'uses Shared.Ctl;', '', '{$IF CTextOnly > 1}', '{$IFEND}', '{ CTextDead }',
      'procedure RunTwo;', 'begin', '  Beat;', '  GLive:= 1;', 'end;', '', 'end.']));
    WriteProject(Fx, 'P1', 'P1Main');
    WriteProject(Fx, 'P2', 'P2Main');
    var Db1: string:= Fx.P('P1.sqlite');
    var Db2: string:= Fx.P('P2.sqlite');
    var Manifest: string:= Fx.P('drag-lint.json');
    { the names stand in the interface part (2.18) }
    Fx.Put('drag-lint.json', TT5.L(['{', '  "params": { "unused-global": { "sections": "all" } },', '  "settings": { "defaultPlatform": "Win64" },', '  "indexes": {', '    "outDir": "' + Fx.Work.Replace('\', '\\') + '",', '    "sections": [',
      '      { "name": "P1", "include": ["' + Fx.P('P1').Replace('\', '\\') + '"] },', '      { "name": "P2", "include": ["' + Fx.P('P2').Replace('\', '\\') + '"] }', '    ]', '  }', '}']));
    Chk('I1', TT5.Code(Fx, ['index', '--project', Fx.P('P1\P1.dproj'), '--db', Db1, '--quiet']) = 0);
    Chk('I2', TT5.Code(Fx, ['index', '--project', Fx.P('P2\P2.dproj'), '--db', Db2, '--quiet']) = 0);
    var Both: string:= TT5.Both(Fx, ['sql', '--query', 'SELECT COUNT(*) FROM files WHERE path LIKE ''%Shared.Ctl.pas''', '--db', Db2]);
    Chk('PRE', C4Rx(Both, '\b1\b'), Both);
    var U: string:= LintP1(Fx, Db1, Manifest, 'unused-global');
    Chk('U1', C4Rx(U, 'DeadBeat'), U);
    Chk('U2', C4Rx(U, 'GDead'), U);
    Chk('U3', not C4Rx(U, '\bBeat\b'), U);
    Chk('U4', not C4Rx(U, 'GLive'), U);
    Chk('U5', not C4Rx(U, 'CTextOnly'), U);
    Chk('U6', C4Rx(U, 'CTextDead'), U);
    Chk('U7', not C4Rx(U, 'withheld as undecidable'), U);
    Sleep(2000);  // dl:ok magic-literal@8843, large-magic-number@8843 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    var M2: string:= Fx.P('P2\P2Main.pas');
    System.IOUtils.TFile.AppendAllText(M2, #13#10, TEncoding.ASCII);
    System.IOUtils.TFile.SetLastWriteTime(M2, Now + 5 / 1440);  // dl:ok magic-literal@6ea7, large-magic-number@6ea7 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    var S: string:= LintP1(Fx, Db1, Manifest, 'unused-global');
    Chk('S1', not C4Rx(S, 'DeadBeat'), S);
    Chk('S2', not C4Rx(S, 'GDead'), S);
    Chk('S3', C4Rx(S, 'note: cross-project: \d+ check\(s\) on units shared with P2 were withheld as undecidable'), S);
    var Ctl: string:= Fx.P('shared\Shared.Ctl.pas');
    var Src: string:= System.IOUtils.TFile.ReadAllText(Ctl);
    Src:= Src.Replace('  GDead: Integer;', '  GDead: Integer; // dl:ok unused-global -- test: sibling index stale');
    Src:= ReplaceFirst(Src, 'procedure DeadBeat;', 'procedure DeadBeat; // dl:ok unused-public-symbol -- test: sibling index stale');
    Src:= ReplaceFirst(Src, 'procedure Beat;', 'procedure Beat; // dl:ok bare-except -- CONTROL: no such finding, must stay unused');
    Fx.Put('shared\Shared.Ctl.pas', Src);
    TT5.Both(Fx, ['index', '--project', Fx.P('P1\P1.dproj'), '--db', Db1, '--quiet']);
    var O: string:= LintP1(Fx, Db1, Manifest, 'unused-global,review-marker-unused');
    Chk('D1', C4Rx(O, 'review-marker-unused[^\n]*bare-except|bare-except[^\n]*review-marker-unused'), O);
    Chk('D2', not C4Rx(O, 'unused-public-symbol" no longer'), O);
    Chk('D3', not C4Rx(O, 'unused-global" no longer'), O);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e5SharedUnitScopeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e5SharedUnitScopeTest.T1SharedUnitScopeCheck(const pId: string);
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
  TC4Registry.Add('T1SharedUnitScopeCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e5SharedUnitScopeTest);

end.
