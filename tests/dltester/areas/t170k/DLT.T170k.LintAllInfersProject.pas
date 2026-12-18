unit DLT.T170k.LintAllInfersProject;

/// <summary>Twin of run_lintall_infers_project_for_unit_not_in_dpr.ps1: the canonical `lint-all --db &lt;db&gt;` evaluates unit-not-in-dpr by INFERRING the project file from the manifest section that owns that DB. Fixture: P.dproj lists App.Main and Lib.Absent, P.dpr uses only App.Main, a local .drag-lint.json claims P.dproj, the DB is _D-RAG\P.sqlite; the engine runs hermetic (no machine drag-lint.json) with the scratch folder as cwd. Checks: 1 Lib.Absent is reported by a bare `lint-all --db`; 2 positive control (explicit --project reports it); 3 the inferred run is not scoped, 3b an explicit run is; 4 a DB no section claims reports nothing; 5 App.Main is never reported. Finding lines are taken after stripping the engine's `lint-all:` status channel.</summary>
/// <remarks>All 6 checks of the runner, one test case each (ids = the runner's Check names). Always a spawned engine (cwd and the manifest walk-up are the subject). Scratch folder deleted at the end of the fixture. Category t170k.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_lintall_infers_project_for_unit_not_in_dpr.ps1 twin.</summary>
  [TestFixture]
  [Category('t170k')]
  TDLT170kLintAllInfersProjectTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1InferProjectCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

const
  CTimeoutMs = 600000;
  CEmptyUnit = 'unit %s;'#10#10'interface'#10#10'implementation'#10#10'end.'#10;
  CDpr = 'program P;'#10#10'uses'#10'  App.Main in ''App.Main.pas'';'#10#10'begin'#10'end.'#10;
  CDproj = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10'    <PropertyGroup>'#10'        <MainSource>P.dpr</MainSource>'#10'    </PropertyGroup>'#10 +
    '    <ItemGroup>'#10'        <DCCReference Include="App.Main.pas"/>'#10'        <DCCReference Include="Lib.Absent.pas"/>'#10'    </ItemGroup>'#10'</Project>'#10;

/// <summary>The runner's DprFindingLines: the lines of a lint-all answer that name unit-not-in-dpr, minus the `lint-all:` status channel, joined with LF.</summary>
function DprFindingLines(const pText: string): string;
begin
  Result:= '';
  for var L: string in pText.Replace(#13#10, #10).Split([#10]) do
    if (not TRegEx.IsMatch(L, '^\s*lint-all:')) and TRegEx.IsMatch(L, 'unit-not-in-dpr') then
      Result:= Result + (if Result = '' then '' else #10) + L;
end;

/// <summary>Spawns the hermetic engine in the scratch folder and merges stdout and stderr (the runner's 2&gt;&amp;1).</summary>
function LintAll(pFx: TC4Fx; const pArgs: array of string): string;
begin
  Result:= TDLProcess.Run(TT3.HermeticExe, pArgs, pFx.Work, CTimeoutMs).Both;
end;

procedure TDLT170kLintAllInfersProjectTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1InferProjectCheck');
  var Fx: TC4Fx:= TC4Fx.Create('t170k-inferproj');
  try
    Fx.Put('Lib.Absent.pas', Format(CEmptyUnit, ['Lib.Absent']));
    Fx.Put('App.Main.pas', Format(CEmptyUnit, ['App.Main']));
    Fx.Put('P.dpr', CDpr);
    Fx.Put('P.dproj', CDproj);
    var Dproj: string:= Fx.P('P.dproj');
    Fx.Put('.drag-lint.json', '{'#10'  "indexes": {'#10'    "sections": ['#10'      { "name": "FixtureP", "include": ["' + Dproj.Replace('\', '\\') + '"] }'#10'    ]'#10'  }'#10'}'#10);
    var Db: string:= Fx.P('_D-RAG\P.sqlite');
    TDirectory.CreateDirectory(Fx.P('_D-RAG'));
    LintAll(Fx, ['index', '--project', Dproj, '--db', Db]);
    var Inferred: string:= LintAll(Fx, ['lint-all', '--db', Db, '--rule', 'unit-not-in-dpr']);
    var Explicit: string:= LintAll(Fx, ['lint-all', '--db', Db, '--project', Dproj, '--rule', 'unit-not-in-dpr']);
    var StrayDb: string:= Fx.P('stray.sqlite');
    if TFile.Exists(Db) then
      TFile.Copy(Db, StrayDb);
    var Stray: string:= LintAll(Fx, ['lint-all', '--db', StrayDb, '--rule', 'unit-not-in-dpr']);
    var InfFind: string:= DprFindingLines(Inferred);
    var ExpFind: string:= DprFindingLines(Explicit);
    var StrayFind: string:= DprFindingLines(Stray);
    FRec.Add('1. Lib.Absent IS reported by a bare `lint-all --db`', TRegEx.IsMatch(InfFind, 'Lib\.Absent', [roIgnoreCase]), 'unit-not-in-dpr lines=[' + InfFind + ']');
    FRec.Add('2. positive control: explicit --project still reports it', TRegEx.IsMatch(ExpFind, 'Lib\.Absent', [roIgnoreCase]), 'unit-not-in-dpr lines=[' + ExpFind + ']');
    FRec.Add('3. inference does NOT scope the run (no --project scope line)', not TRegEx.IsMatch(Inferred, 'belong to the project''s', [roIgnoreCase]), 'inferred=' + Inferred);
    FRec.Add('3b. explicit --project DOES scope (proves check 3 can fail)', TRegEx.IsMatch(Explicit, 'belong to the project''s', [roIgnoreCase]), 'explicit=' + Explicit);
    FRec.Add('4. an unclaimed DB reports no unit-not-in-dpr finding', StrayFind = '', 'unit-not-in-dpr lines=[' + StrayFind + ']');
    FRec.Add('5. App.Main is NOT reported (it IS in the .dpr)', not TRegEx.IsMatch(InfFind, 'App\.Main', [roIgnoreCase]), 'unit-not-in-dpr lines=[' + InfFind + ']');
  finally
    Fx.Free;
  end;
end;

procedure TDLT170kLintAllInfersProjectTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170kLintAllInfersProjectTest.T1InferProjectCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1InferProjectCheck', ['1. Lib.Absent IS reported by a bare `lint-all --db`', '2. positive control: explicit --project still reports it',
    '3. inference does NOT scope the run (no --project scope line)', '3b. explicit --project DOES scope (proves check 3 can fail)', '4. an unclaimed DB reports no unit-not-in-dpr finding',
    '5. App.Main is NOT reported (it IS in the .dpr)']);
  TDUnitX.RegisterTestFixture(TDLT170kLintAllInfersProjectTest);

end.
