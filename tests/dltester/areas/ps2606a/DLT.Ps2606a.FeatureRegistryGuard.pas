unit DLT.Ps2606a.FeatureRegistryGuard;

/// <summary>Twin of run_feature_registry_guard.ps1: every live surface (--help verb, subcommand, IDE caption, MCP tool, rule, chart question, release exe) has a registry entry or an exemption with a reason, every entry points at something that exists, and every generated page is byte-identical to a fresh render. The checks live in featuregen.exe; this twin runs `check --level full` and `build --all --check` on this checkout.</summary>
/// <remarks>4 checks: the runner's two printed Checks and its two [CTRL] stages (there a GUARD BROKEN exit, here a red check each; a broken stage also fails the checks behind it, never a pass). A missing or stale featuregen.exe is rebuilt with build\_build_featuregen_local.bat. The plugin index of this checkout (src\delphi-plugin\_D-RAG, gitignored) is refreshed first, because check B reads the menu tree from it. The engine is the engine under test (run_dltester.ps1 -Exe), whose companions the harness checks, so the runner's rules\ mirroring has no counterpart. Category ps2606a.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_feature_registry_guard.ps1 twin.</summary>
  [TestFixture]  // dl:ok middle-man@7446 -- REVIEWED 2026-12-24 PS26-06A: DUnitX fixture shape: DUnitX calls the methods by RTTI, the recorder holds the verdicts
  [Category('ps2606a')]
  TDLPs2606aFeatureRegistryGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the controls and the two real-tree checks once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1FeatureRegistryCheck(const pId: string);
  end;

/// <summary>The engine whose live surface the registry guard checks.</summary>
/// <param name="pRepo">Checkout root.</param>
/// <param name="pAsked">The engine asked for; '' = choose.</param>
/// <param name="pWhy">Receives the GUARD BROKEN text naming both candidates when the result is ''.</param>
/// <returns>pAsked when given; else the deployed engine of pRepo, else its own Debug build; '' when there is none.</returns>
function RegistryGuardEngine(const pRepo, pAsked: string; out pWhy: string): string;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process;

const
  ID_FRESH = 'control: the freshness rule refuses a missing and a stale featuregen.exe and accepts a fresh one';
  ID_SEED = 'control: a seeded bad entry fails check A and is named; the unseeded copy never names it';
  ID_CHECK = 'registry check A-E: no failures';
  ID_CURRENT = 'every generated output is current';
  FG_DIR = 'src\tools\featuregen';
  SEED_ENTRY = 'zz-guard-control';
  LIMIT_MS = 600000;
  MAX_LINES = 20;

function RegistryGuardEngine(const pRepo, pAsked: string; out pWhy: string): string;
begin
  pWhy:= '';
  if pAsked <> '' then Exit(pAsked);
  var Deployed: string:= TPath.Combine(pRepo, 'third_party\dll-win64\drag-lint.exe');
  if TFile.Exists(Deployed) then Exit(Deployed);
  var Built: string:= TPath.Combine(pRepo, 'src\cli\Win64\Debug\drag-lint.exe');
  if TFile.Exists(Built) then Exit(Built);
  pWhy:= 'GUARD BROKEN: no engine: neither ' + Deployed + ' nor ' + Built + ' exists (pass -Exe)';
  Result:= '';
end;

/// <summary>Why the featuregen.exe of pRepo may not be used as it is ('' = it is current): missing, or older than its own *.pas / *.dpr or the console model unit it compiles (the rule of tools\featuregen-ensure.ps1).</summary>
function StaleReason(const pRepo: string): string;
begin
  var Dir: string:= TPath.Combine(pRepo, FG_DIR);
  var Exe: string:= TPath.Combine(Dir, 'featuregen.exe');
  if not TFile.Exists(Exe) then Exit('featuregen.exe is missing: ' + Exe);
  var Sources: TArray<string>:= TDirectory.GetFiles(Dir, '*.pas') + TDirectory.GetFiles(Dir, '*.dpr');
  var Model: string:= TPath.Combine(pRepo, 'src\tools\dl-console\DRagLint.Console.Model.pas');
  if TFile.Exists(Model) then Sources:= Sources + [Model];
  for var F: string in Sources do
    if TFile.GetLastWriteTimeUtc(F) > TFile.GetLastWriteTimeUtc(Exe) then
      Exit('featuregen.exe is older than its sources (' + ExtractFileName(F) + '): ' + Exe);
  Result:= '';
end;

/// <summary>An up-to-date featuregen.exe of this checkout (FEATUREGEN_EXE when set), rebuilt when missing or stale.</summary>
/// <exception cref="EFileNotFoundException">FEATUREGEN_EXE names no file, or the rebuild failed.</exception>
function FeatureGenExe: string;
begin
  Result:= GetEnvironmentVariable('FEATUREGEN_EXE');
  if Result <> '' then
  begin
    if not TFile.Exists(Result) then raise EFileNotFoundException.Create('featuregen.exe not found: ' + Result);
    Exit;
  end;
  Result:= TDLPaths.Repo(FG_DIR + '\featuregen.exe');
  var Reason: string:= StaleReason(TDLPaths.RepoRoot);
  if Reason = '' then Exit;
  var Log: string:= TDLProcess.Run('cmd.exe', ['/c', TDLPaths.Repo('build\_build_featuregen_local.bat')], TDLPaths.RepoRoot, LIMIT_MS).Both;
  if (not Log.Contains('BUILD_EXITCODE=0')) or TRegEx.IsMatch(Log, '\[dcc\w*\] Error|: error ') or not TFile.Exists(Result) then
    raise EFileNotFoundException.Create(Reason + '; the rebuild with build\_build_featuregen_local.bat FAILED');
end;

/// <summary>The part of a featuregen output a red check shows: its lines without the [NOTE] ones.</summary>
function FailText(const pR: TDLProcResult): string;
begin
  var Shown: TArray<string>:= ['(exit ' + IntToStr(pR.ExitCode) + ')'];
  for var L: string in pR.Both.Replace(#13, '').Split([#10]) do
    if (L.Trim <> '') and not L.Contains('[NOTE]') and (Length(Shown) <= MAX_LINES) then
      Shown:= Shown + [L.Trim];
  Result:= string.Join(' ', Shown);
end;

/// <summary>Control 0: the freshness rule on a scratch folder with a missing, an old and a new exe.</summary>
function FreshnessControl(pFx: TC4Fx; out pDetail: string): Boolean;
begin
  var Root: string:= pFx.P('fresh');
  var Exe: string:= TPath.Combine(Root, FG_DIR + '\featuregen.exe');
  pFx.Put('fresh\' + FG_DIR + '\x.pas', 'unit x;'#13#10);
  var Missing: string:= StaleReason(Root);
  pFx.Put('fresh\' + FG_DIR + '\featuregen.exe', 'x');
  TFile.SetLastWriteTimeUtc(Exe, IncHour(TTimeZone.Local.ToUniversalTime(Now), -1));
  var Old: string:= StaleReason(Root);
  TFile.SetLastWriteTimeUtc(Exe, IncHour(TTimeZone.Local.ToUniversalTime(Now), 1));
  var Fresh: string:= StaleReason(Root);
  Result:= Missing.Contains('is missing') and Old.Contains('older than its sources') and (Fresh = '');
  pDetail:= 'missing: "' + Missing + '", stale: "' + Old + '", fresh: "' + Fresh + '"';
end;

/// <summary>The seeded-defect control: `check --level wellformed` on a scratch copy of the registry, first unseeded, then with one bad entry.</summary>
/// <remarks>The scratch tree has no src\, build\ or tools\, so check A also reports the paths entries name; only the seeded run may name the seeded entry.</remarks>
function SeedControl(pFx: TC4Fx; const pExe: string; out pDetail: string): Boolean;
begin
  var Root: string:= pFx.P('repo');
  TDirectory.CreateDirectory(TPath.Combine(Root, 'docs'));
  TDirectory.Copy(TDLPaths.Repo('features'), TPath.Combine(Root, 'features'));
  TDirectory.Copy(TDLPaths.Repo('docs\wiki'), TPath.Combine(Root, 'docs\wiki'));
  TFile.Copy(TDLPaths.Repo('CHANGELOG.md'), TPath.Combine(Root, 'CHANGELOG.md'));
  var Clean: TDLProcResult:= TDLProcess.Run(pExe, ['check', '--level', 'wellformed', '--repo', Root], '', LIMIT_MS);
  TFile.WriteAllText(TPath.Combine(Root, 'features\entries\' + SEED_ENTRY + '.json'), '{'#10'  "id": "' + SEED_ENTRY + '",'#10'  "zzUnknownKey": 1'#10'}'#10, TEncoding.ASCII);
  var Red: TDLProcResult:= TDLProcess.Run(pExe, ['check', '--level', 'wellformed', '--repo', Root], '', LIMIT_MS);
  Result:= (not Clean.Both.Contains(SEED_ENTRY)) and (Red.ExitCode = 1) and Red.Both.Contains(SEED_ENTRY + '.json');
  pDetail:= 'unseeded ' + FailText(Clean) + ' seeded ' + FailText(Red);
end;

procedure TDLPs2606aFeatureRegistryGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  for var Id: string in [ID_FRESH, ID_SEED, ID_CHECK, ID_CURRENT] do
    FRec.Add(Id, False, 'GUARD BROKEN: an earlier stage stopped the guard');
  var Repo: string:= TDLPaths.RepoRoot;
  var Fx: TC4Fx:= TC4Fx.Create('ps2606a-reg');
  try
    var Detail: string;
    var Ok: Boolean:= FreshnessControl(Fx, Detail);
    FRec.Add(ID_FRESH, Ok, Detail);
    if not Ok then Exit;
    var Exe: string:= FeatureGenExe;
    var Why: string;
    var Engine: string:= RegistryGuardEngine(Repo, TDLPaths.EngineExe, Why);
    if Engine = '' then raise EFileNotFoundException.Create(Why);
    Ok:= SeedControl(Fx, Exe, Detail);
    FRec.Add(ID_SEED, Ok, Detail);
    if not Ok then Exit;
    var PluginDb: string:= TPath.Combine(Repo, 'src\delphi-plugin\_D-RAG\dclDragLintWizard.sqlite');
    TDirectory.CreateDirectory(ExtractFileDir(PluginDb));
    TDLProcess.Run(Engine, ['index', '--project', TPath.Combine(Repo, 'src\delphi-plugin\dclDragLintWizard.dproj'), '--db', PluginDb], '', LIMIT_MS);
    var R: TDLProcResult:= TDLProcess.Run(Exe, ['check', '--level', 'full', '--repo', Repo, '--engine', Engine], '', LIMIT_MS);
    FRec.Add(ID_CHECK, R.ExitCode = 0, FailText(R));
    R:= TDLProcess.Run(Exe, ['build', '--all', '--check', '--repo', Repo, '--engine', Engine], '', LIMIT_MS);
    FRec.Add(ID_CURRENT, R.ExitCode = 0, FailText(R));
  finally
    Fx.Free;
  end;
end;

procedure TDLPs2606aFeatureRegistryGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2606aFeatureRegistryGuardTest.T1FeatureRegistryCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FeatureRegistryCheck', [ID_FRESH, ID_SEED, ID_CHECK, ID_CURRENT]);
  TDUnitX.RegisterTestFixture(TDLPs2606aFeatureRegistryGuardTest);

end.