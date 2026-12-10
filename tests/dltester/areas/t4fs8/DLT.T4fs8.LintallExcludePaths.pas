unit DLT.T4fs8.LintallExcludePaths;

/// <summary>Twin of run_lintall_project_rules_honour_exclude_paths.ps1: lint-all's PROJECT-WIDE pass (store-backed rules) honours exclude_paths exactly like its per-file pass: with exclude_paths set no finding is reported against the vendored subtree (and the run still says what it skipped), with exclude_paths empty the vendored file DOES report (positive controls, indexed precondition), global-only-uses-edge, duplicate-global-decl and uses-global-census obey the same filter by name, and the owned files still report in the same run (live controls).</summary>
/// <remarks>All 14 label occurrences of the runner (the repeated control texts of the three by-name groups carry the rule name as a suffix so every check id is unique). A private app + third_party fixture is indexed into a scratch DB; every verb is a spawned process with the fixture repo as working directory. No real database. Category t4fs8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_lintall_project_rules_honour_exclude_paths.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs8')]
  TDLT4fs8LintallExcludePathsTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ExcludePathsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  UVendor = 'unit uVendor;'#10'interface'#10'const'#10'  CVendDup = 7;'#10'/// <summary>Vendored upstream binding; not ours to restyle.</summary>'#10'/// <remarks>'#10 +
    '/// <!-- drag-lint:auto BEGIN -->'#10'/// <para>Used by: NoSuchUnit.NoSuchCaller (NoSuchUnit.pas)</para>'#10'/// <para>Used in units: NoSuchUnit</para>'#10 +
    '/// <!-- drag-lint:auto END -->'#10'/// </remarks>'#10'function ts_query_cursor_new(const AName: string): Integer;'#10 +
    '/// <summary>Exported and never called, upstream''s business.</summary>'#10'function ts_language_state_count(const AName: string): Integer;'#10'implementation'#10 +
    'function ts_query_cursor_new(const AName: string): Integer;'#10'begin'#10'  Result := Length(AName);'#10'end;'#10 +
    'function ts_language_state_count(const AName: string): Integer;'#10'begin'#10'  Result := Length(AName) + 1;'#10'end;'#10'end.'#10;
  UApp = 'unit uApp;'#10'interface'#10'uses uVendor;'#10'const'#10'  CAppDup = 9;'#10'/// <summary>Ours, and deliberately stale.</summary>'#10'/// <remarks>'#10 +
    '/// <!-- drag-lint:auto BEGIN -->'#10'/// <para>Used by: NoSuchUnit.NoSuchCaller (NoSuchUnit.pas)</para>'#10'/// <para>Used in units: NoSuchUnit</para>'#10 +
    '/// <!-- drag-lint:auto END -->'#10'/// </remarks>'#10'function AppDo(const AName: string): Integer;'#10'/// <summary>Ours, exported, never called.</summary>'#10 +
    'function AppUnusedThing(const AName: string): Integer;'#10'implementation'#10'function AppDo(const AName: string): Integer;'#10'begin'#10 +
    '  Result := ts_query_cursor_new(AName);'#10'end;'#10'function AppUnusedThing(const AName: string): Integer;'#10'begin'#10'  Result := Length(AName) + 2;'#10'end;'#10'end.'#10;
  UGlob = 'unit uGlob;'#10'interface'#10'var'#10'  gTheOnlyLink: Boolean;'#10'implementation'#10'end.'#10;
  UVendorReader = 'unit uVendorReader;'#10'interface'#10'const'#10'  CVendDup = 7;'#10'uses uGlob;'#10'function VendorReads: Boolean;'#10'implementation'#10 +
    'function VendorReads: Boolean;'#10'begin'#10'  Result:= gTheOnlyLink;'#10'end;'#10'end.'#10;
  UAppReader = 'unit uAppReader;'#10'interface'#10'uses uGlob;'#10'const'#10'  CAppDup = 9;'#10'function AppReads: Boolean;'#10'implementation'#10'function AppReads: Boolean;'#10 +
    'begin'#10'  Result:= gTheOnlyLink;'#10'end;'#10'end.'#10;
  AppDpr = 'program App;'#10'uses'#10'  uApp in ''uApp.pas'','#10'  uGlob in ''uGlob.pas'','#10'  uAppReader in ''uAppReader.pas'','#10 +
    '  uVendorReader in ''..\third_party\uVendorReader.pas'','#10'  uVendor in ''..\third_party\uVendor.pas'';'#10'begin'#10'  Writeln(AppDo(''x''));'#10 +
    '  Writeln(AppReads);'#10'  Writeln(VendorReads);'#10'end.'#10;
  CfgOn = '{ "own_paths": ["*\\third_party\\*"], "exclude_paths": ["*\\third_party\\*"], "enabled": ["global-only-uses-edge", "uses-global-census"] }';
  CfgOff = '{ "own_paths": ["*\\third_party\\*"], "exclude_paths": [], "enabled": ["global-only-uses-edge", "uses-global-census"] }';
  PosVendorReader = 'POSITIVE CONTROL: the vendored reader reports it when NOT excluded';
  LiveOwnedReader = 'LIVE CONTROL: the owned reader still reports it in the same run';

function FileLines(const pPath: string): TArray<string>;
begin
  Result:= if TFile.Exists(pPath) then TFile.ReadAllLines(pPath) else nil;
end;

function Findings(const pFile, pKey, pRule: string): Integer;
begin
  Result:= 0;
  for var L: string in FileLines(pFile) do
    if S8Match(L, pKey) and ((pRule = '') or S8Match(L, pRule)) and ((pRule <> '') or S8Match(L, '\[(error|warning|info|hint)\]')) then Inc(Result);
end;

function Vendor(const pFile, pRule: string): Integer;
begin
  Result:= 0;
  for var L: string in FileLines(pFile) do
    if S8Match(L, 'third_party') and S8Match(L, '\[(error|warning|info|hint)\]') and ((pRule = '') or S8Match(L, pRule)) then Inc(Result);
end;

function Both(const pFile, pKey, pRule: string): Integer;
begin
  Result:= 0;
  for var L: string in FileLines(pFile) do
    if S8Match(L, pKey) and S8Match(L, pRule) then Inc(Result);
end;

procedure TDLT4fs8LintallExcludePathsTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1ExcludePathsCheck');
  var Fx: TC4Fx:= TC4Fx.Create('t4fs8-lintallexcl');
  try
    var Repo: string:= Fx.P('repo');
    var App: string:= TPath.Combine(Repo, 'app');
    var Vend: string:= TPath.Combine(Repo, 'third_party');
    var Drag: string:= TPath.Combine(App, '_D-RAG');
    Fx.Cwd:= Repo;
    S8WriteAscii(TPath.Combine(Vend, 'uVendor.pas'), UVendor);
    S8WriteAscii(TPath.Combine(App, 'uApp.pas'), UApp);
    S8WriteAscii(TPath.Combine(App, 'uGlob.pas'), UGlob);
    S8WriteAscii(TPath.Combine(Vend, 'uVendorReader.pas'), UVendorReader);
    S8WriteAscii(TPath.Combine(App, 'uAppReader.pas'), UAppReader);
    S8WriteAscii(TPath.Combine(App, 'App.dpr'), AppDpr);
    S8WriteAscii(TPath.Combine(Drag, 'drag-lint-project.json'), '{ "ownRoots": [".."] }');
    var CfgOnPath: string:= TPath.Combine(Repo, 'drag-lint-lint.json');
    var CfgOffPath: string:= TPath.Combine(Repo, 'drag-lint-lint-noexclude.json');
    S8WriteAscii(CfgOnPath, CfgOn);
    S8WriteAscii(CfgOffPath, CfgOff);
    var Db: string:= TT4fDb.Guard(TPath.Combine(Drag, 'app.sqlite'));
    var Proj: string:= TPath.Combine(App, 'App.dpr');
    TT3.Go(Fx, ['index', Repo, '--db', Db]);

    // PRECONDITION: the vendored unit is indexed
    var Q: string:= TT3.Go(Fx, ['query', '--name', 'ts_query_cursor_new', '--db', Db]).Both;
    var InIndex: Boolean:= S8Match(Q, 'ts_query_cursor_new');
    FRec.Add('uVendor is indexed (so excluding it is a real decision)', InIndex);

    // POSITIVE CONTROL: with exclude_paths EMPTY the vendored file DOES report
    var OutOff: string:= Fx.P('off.txt');
    TT3.Go(Fx, ['lint-all', '--project', Proj, '--db', Db, '--config', CfgOffPath, '--output', OutOff]);
    var VOff: Integer:= Vendor(OutOff, '');
    FRec.Add('vendored file produces project-wide findings when NOT excluded', VOff > 0, IntToStr(VOff) + ' finding(s)');

    // THE ASSERTION: with exclude_paths SET, no vendored finding survives
    var OutOn: string:= Fx.P('on.txt');
    var OOn: string:= TT3.Go(Fx, ['lint-all', '--project', Proj, '--db', Db, '--config', CfgOnPath, '--output', OutOn]).Both;
    var VOn: Integer:= Vendor(OutOn, '');
    FRec.Add('no finding is reported against an excluded path', VOn = 0, IntToStr(VOn) + ' leaked');
    FRec.Add('the run still says what it skipped', S8Match(OOn, 'skipped by exclude_paths'), S8FirstLineMatching(OOn, 'exclude_paths'));

    // BY NAME: global-only-uses-edge
    FRec.Add(PosVendorReader + ' (global-only-uses-edge)', Vendor(OutOff, 'global-only-uses-edge') > 0, 'if this is 0 the assertion below proves nothing');
    FRec.Add('no global-only-uses-edge survives against an excluded path', Vendor(OutOn, 'global-only-uses-edge') = 0);
    FRec.Add(LiveOwnedReader + ' (global-only-uses-edge)', Both(OutOn, 'uAppReader', 'global-only-uses-edge') > 0, 'otherwise the rule was simply off');

    // BY NAME: duplicate-global-decl
    FRec.Add('POSITIVE CONTROL: the vendored pair reports it when NOT excluded', Vendor(OutOff, 'duplicate-global-decl') > 0, 'if this is 0 the assertion below proves nothing');
    FRec.Add('no duplicate-global-decl survives against an excluded path', Vendor(OutOn, 'duplicate-global-decl') = 0);
    FRec.Add('LIVE CONTROL: the owned pair still reports it in the same run', Both(OutOn, 'CAppDup', 'duplicate-global-decl') > 0, 'otherwise the rule was simply off');

    // BY NAME: uses-global-census
    FRec.Add(PosVendorReader + ' (uses-global-census)', Vendor(OutOff, 'uses-global-census') > 0, 'if this is 0 the assertion below proves nothing');
    FRec.Add('no uses-global-census survives against an excluded path', Vendor(OutOn, 'uses-global-census') = 0);
    FRec.Add(LiveOwnedReader + ' (uses-global-census)', Both(OutOn, 'uAppReader', 'uses-global-census') > 0, 'otherwise the rule was simply off');

    // LIVE CONTROL: the owned file is still reported in the SAME run
    var Owned: Integer:= Findings(OutOn, 'uApp\.pas', '');
    FRec.Add('owned file still produces project-wide findings with exclude_paths set', Owned > 0, IntToStr(Owned) + ' finding(s)');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs8LintallExcludePathsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs8LintallExcludePathsTest.T1ExcludePathsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ExcludePathsCheck', ['uVendor is indexed (so excluding it is a real decision)', 'vendored file produces project-wide findings when NOT excluded',
    'no finding is reported against an excluded path', 'the run still says what it skipped', PosVendorReader + ' (global-only-uses-edge)',
    'no global-only-uses-edge survives against an excluded path', LiveOwnedReader + ' (global-only-uses-edge)',
    'POSITIVE CONTROL: the vendored pair reports it when NOT excluded', 'no duplicate-global-decl survives against an excluded path',
    'LIVE CONTROL: the owned pair still reports it in the same run', PosVendorReader + ' (uses-global-census)', 'no uses-global-census survives against an excluded path',
    LiveOwnedReader + ' (uses-global-census)', 'owned file still produces project-wide findings with exclude_paths set']);
  TDUnitX.RegisterTestFixture(TDLT4fs8LintallExcludePathsTest);

end.
