unit DLT.V290pszero29.PublishRelease;

/// <summary>The release orchestrator tools\publish-release.ps1 runs its steps in order and stops at the first that fails, an engine that an
/// action overwrote is restored byte for byte (tools\lib\ReleaseGuard.ps1), and the page gate stops publish-wiki.ps1 and
/// pack-lint-release.ps1 before they clone or stage anything.</summary>
/// <remarks>Twin of tests\autotest\run_publish_release_guard.ps1: 31 checks = 31 tests, the same labels. The scripts are the subject. Only the
/// dry run touches this repository; every other run is a copy in a scratch tree whose step scripts write their name to steps.log, so no
/// build, battery, wiki or pack can be reached. Category v290pszero29.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_publish_release_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('v290pszero29')]
  TDLPz29PublishReleaseTest = class
  strict private
    type
      { one run of the orchestrator in a stub tree }
      TStubRun = record
        ExitCode: Integer;
        Text: string;
        Steps: string;
        EngineHash: string;
        function Detail: string;
      end;
    var
      FRec: TC4Rec;
      FFx: TC4Fx;
    procedure Put(const pName, pText: string);
    procedure NewStubTree(const pName: string);
    function RunStub(const pName: string; const pExtra: array of string; const pVersion: string = '9.9.9-alpha'): TStubRun;
    function RunScript(const pScript: string; const pArgs: array of string): TStubRun;
    procedure CheckBackup;
    procedure CheckDryRun;
    procedure CheckWrongVersion;
    procedure CheckStubRuns;
    procedure CheckStubStops;
    procedure CheckPlainVersion;
    procedure CheckGates;
    procedure CheckTexts;
    procedure CheckMissingTool;
  public
    /// <summary>Runs every section once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">The runner's label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure Pz29PublishReleaseCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T2i1.Common,
  DLT.Temp,
  DLT.TwinKit,
  DLT.V290pszero29.Common;

const
  PWSH = 'pwsh.exe';
  ORCHESTRATOR = 'tools\publish-release.ps1';
  GUARD_LIB = 'tools\lib\ReleaseGuard.ps1';
  SITE_PAGES = 'WWW\help\dl';
  GATE = 'tools\featuregen-gate.ps1';
  WIKI = 'tools\publish-wiki.ps1';
  PACK = 'build\pack-lint-release.ps1';
  MODEL = 'src\core\DRagLint.Core.Model.pas';
  STUB_ENGINE = 'third_party\dll-win64\drag-lint.exe';
  FEATUREGEN_ENV = 'FEATUREGEN_EXE';
  ID_LIB = 'ReleaseGuard.ps1 present';
  ID_ORCH = 'publish-release.ps1 present';
  ID_UNDONE = 'an action that overwrites the engine is undone, sha verified';
  ID_BAK_GONE = 'the backup file is removed after a verified restore';
  ID_THROWS = 'an action that throws still restores, and the error is reported';
  ID_SABOTAGE = 'POSITIVE CONTROL: a sabotaged restore is reported, never silent';
  ID_DRY_EXIT = 'dry run exits 0 on the live version';
  ID_DRY_ALL = 'dry run lists all seven steps';
  ID_DRY_ORDER = 'steps are in order: build, generate -Check, manual, battery, wiki, installer, tag';
  ID_DRY_SAYS = 'dry run says it is a dry run and ran the -Check gate';
  ID_VERSION = 'a version that is not DRAGLINT_VERSION stops at preflight';
  ID_STUB_ALL = 'stub run: every step runs, in order build,gate,manual,battery,wiki,installer';
  ID_STUB_ONCE = 'stub run: the manual is built exactly once';
  ID_STUB_ENGINE = 'stub run: the deployed engine is untouched and no zip is built or named (B-01 / T-19)';
  ID_GATE_STOP = 'POSITIVE CONTROL: a stale-pages gate stops the run at step 2, nothing after it runs';
  ID_GATE_DRY = 'POSITIVE CONTROL: a stale-pages gate fails the dry run too';
  ID_INST_STOP = 'a failing installer build stops at step 6 and the engine is untouched';
  ID_SKIPS = '-SkipBuild and -SkipBattery skip exactly those steps';
  ID_DRY_ONLY = 'a dry run executes the gate and nothing else';
  ID_HEADING = 'version 2.0.0: a v2.0.0-alpha heading is not the v2.0.0 heading';
  ID_HEADING_OK = 'POSITIVE CONTROL: version 2.0.0 with its own heading passes the preflight';
  ID_WIKI_STALE = 'publish-wiki.ps1: a stale gate refuses, before any clone';
  ID_PACK_STALE = 'pack-lint-release.ps1: a stale gate refuses, before anything is staged';
  ID_WIKI_OK = 'POSITIVE CONTROL: publish-wiki.ps1 passes a current gate through to the clone';
  ID_PACK_OK = 'POSITIVE CONTROL: pack-lint-release.ps1 passes a current gate through to staging';
  ID_WIKI_TEXT = 'publish-wiki.ps1 runs featuregen-gate.ps1 before cloning';
  ID_PACK_TEXT = 'pack-lint-release.ps1 runs featuregen-gate.ps1 before msbuild';
  ID_STEP6 = 'step 6 invokes installer\Build-Installer.ps1 and builds no zip';
  ID_PLUGIN = 'the plugin build is opt-in (it deploys into the live IDE)';
  ID_GATE_FILE = 'featuregen-gate.ps1 present';
  ID_NO_TOOL = 'POSITIVE CONTROL: a missing featuregen.exe fails the gate and names the path';

function TDLPz29PublishReleaseTest.TStubRun.Detail: string;
begin
  Result:= 'exit=' + IntToStr(ExitCode) + ' steps=' + Steps + ' ' + Text;
end;

procedure TDLPz29PublishReleaseTest.Put(const pName, pText: string);
begin
  FFx.Put(pName, pText.Replace(#13#10, #10).Replace(#10, #13#10));
end;

{ A PowerShell or batch file under the stub root: writes its name to steps.log, ends with 1 when fail-<name> exists. }
function StepPs1(const pRoot, pName, pExtra: string): string;
begin
  Result:= '$ErrorActionPreference = ''Stop'''#10'Add-Content -LiteralPath ' + TPsSubject.Quote(TPath.Combine(pRoot, 'steps.log')) + ' -Value ' + TPsSubject.Quote(pName) + #10 +
    pExtra + #10'if (Test-Path -LiteralPath ' + TPsSubject.Quote(TPath.Combine(pRoot, 'fail-' + pName)) + ') { exit 1 }'#10'exit 0'#10;
end;

function StepBat(const pRoot, pName: string): string;
begin
  Result:= '@echo off'#10'echo ' + pName + '>>"' + TPath.Combine(pRoot, 'steps.log') + '"'#10'if exist "' + TPath.Combine(pRoot, 'fail-' + pName) + '" exit /b 1'#10'exit /b 0'#10;
end;

procedure TDLPz29PublishReleaseTest.NewStubTree(const pName: string);
begin
  var Root: string:= FFx.P(pName);
  Put(pName + '\' + MODEL, 'const DRAGLINT_VERSION = ''9.9.9-alpha'';'#10);
  Put(pName + '\CHANGELOG.md', '# Changelog'#10#10'## v9.9.9-alpha'#10#10'- stub'#10);
  Put(pName + '\' + STUB_ENGINE, '');
  TFile.WriteAllBytes(TPath.Combine(Root, STUB_ENGINE), TBytes.Create(1, 2, 3, 4, 5, 6, 7, 8));
  Put(pName + '\build\build_draglint_win64.bat', StepBat(Root, 'build'));
  Put(pName + '\' + GATE, StepPs1(Root, 'gate', 'Write-Host ''feature pages: current'''));
  Put(pName + '\tools\build-manual.ps1', StepPs1(Root, 'manual', ''));
  Put(pName + '\tests\battery.bat', StepBat(Root, 'battery'));
  Put(pName + '\' + WIKI, StepPs1(Root, 'wiki', ''));
  Put(pName + '\installer\Build-Installer.ps1', 'param([string]$EngineDir, [string]$Plugin32Dir)'#10 + StepPs1(Root, 'installer', ''));
  Put(pName + '\' + GUARD_LIB, '');
  TFile.Copy(TDLPaths.Repo(GUARD_LIB), TPath.Combine(Root, GUARD_LIB), True);
  TFile.Copy(TDLPaths.Repo('tools\lib\WorkTemp.ps1'), TPath.Combine(Root, 'tools\lib\WorkTemp.ps1'), True);
  TFile.Copy(TDLPaths.Repo(ORCHESTRATOR), TPath.Combine(Root, ORCHESTRATOR), True);
end;

function TDLPz29PublishReleaseTest.RunScript(const pScript: string; const pArgs: array of string): TStubRun;
begin
  var A: TArray<string>:= ['-NoProfile', '-File', pScript];
  for var S: string in pArgs do
    A:= A + [S];
  var R: TDLProcResult:= TDLProcess.Run(PWSH, A, FFx.Work);
  Result:= Default(TStubRun);
  Result.ExitCode:= R.ExitCode;
  Result.Text:= R.Both;
end;

function TDLPz29PublishReleaseTest.RunStub(const pName: string; const pExtra: array of string; const pVersion: string): TStubRun;
begin
  var Root: string:= FFx.P(pName);
  var A: TArray<string>:= ['-Version', pVersion, '-Repo', Root];
  for var S: string in pExtra do
    A:= A + [S];
  Result:= RunScript(TPath.Combine(Root, ORCHESTRATOR), A);
  var Log: string:= TPath.Combine(Root, 'steps.log');
  if TFile.Exists(Log) then
    for var L: string in TFile.ReadAllLines(Log) do
      Result.Steps:= Result.Steps + (if Result.Steps = '' then '' else ',') + L.Trim;
  Result.EngineHash:= TTwinKit.HashOf(TPath.Combine(Root, STUB_ENGINE));
end;

procedure TDLPz29PublishReleaseTest.CheckBackup;
const
  AT_RESTORED = 0;
  AT_AFTER = 1;
  AT_ERROR = 2;
  AT_FILE = 3;
begin
  var Engine: string:= FFx.P('drag-lint.exe');
  TFile.WriteAllBytes(Engine, TBytes.Create(1, 2, 3, 4, 5, 6, 7, 8));
  var Before: string:= TTwinKit.HashOf(Engine).ToUpper;
  var Write_: string:= '[IO.File]::WriteAllBytes(' + TPsSubject.Quote(Engine) + ', [byte[]]';
  var Head: string:= 'Invoke-WithEngineBackup -EnginePath ' + TPsSubject.Quote(Engine) + ' -BackupDir ';
  var Tail: string:= '; $r.Restored; $r.ShaAfter; $r.ActionError; (Get-FileHash -LiteralPath ' + TPsSubject.Quote(Engine) + ' -Algorithm SHA256).Hash';
  var Bak3: string:= FFx.P('bak3');
  var A: TArray<TPsAnswer>:= TPsSubject.Ask(PWSH, FFx.Work, TDLPaths.Repo(GUARD_LIB), [
    '$r = ' + Head + TPsSubject.Quote(FFx.P('bak1')) + ' -Action { ' + Write_ + '(9, 9, 9)) }' + Tail,
    '$r = ' + Head + TPsSubject.Quote(FFx.P('bak2')) + ' -Action { ' + Write_ + '(7)); throw ''pack failed'' }' + Tail,
    Head + TPsSubject.Quote(Bak3) + ' -Action { [IO.File]::Delete(' + TPsSubject.Quote(TPath.Combine(Bak3, 'drag-lint.exe.bak')) + '); ' + Write_ + '(5)) }']);
  FRec.Add(ID_UNDONE, SameText(A[0].Item(AT_RESTORED), 'True') and SameText(A[0].Item(AT_AFTER), Before) and SameText(A[0].Item(AT_FILE), Before), A[0].Text);
  FRec.Add(ID_BAK_GONE, (A[0].Error = '') and not TFile.Exists(FFx.P('bak1\drag-lint.exe.bak')), A[0].Text);
  FRec.Add(ID_THROWS, SameText(A[1].Item(AT_RESTORED), 'True') and SameText(A[1].Item(AT_ERROR), 'pack failed') and SameText(A[1].Item(AT_FILE), Before), A[1].Text);
  FRec.Add(ID_SABOTAGE, A[2].Threw('NOT RESTORED'), A[2].Text);
end;

procedure TDLPz29PublishReleaseTest.CheckDryRun;
const
  STEPS: array[0..6] of string = ('build the engine', 'featuregen-gate.ps1', 'build-manual.ps1', 'battery.bat', 'publish-wiki.ps1', 'Build-Installer.ps1', 'git tag');
begin
  var Version: string:= TRegEx.Match(TFile.ReadAllText(TDLPaths.Repo(MODEL)), 'DRAGLINT_VERSION\s*=\s*''([^'']+)''').Groups[1].Value;
  var R: TStubRun:= RunScript(TDLPaths.Repo(ORCHESTRATOR), ['-Version', Version, '-DryRun']);
  { the page gate of the dry run starts the deployed engine and compares the generated pages, which are not in git: a new worktree has neither }
  var Lacks: string:= if not TFile.Exists(TDLPaths.Repo(STUB_ENGINE)) then 'engine in ' + STUB_ENGINE
    else if not TDirectory.Exists(TDLPaths.Repo(SITE_PAGES)) then 'generated pages in ' + SITE_PAGES + ' (featuregen build --all)' else '';
  if (R.ExitCode <> 0) and (GetEnvironmentVariable(DLT_PARTIAL_ENV) = '1') and (Lacks <> '') then
  begin
    for var Id: string in [ID_DRY_EXIT, ID_DRY_ALL, ID_DRY_ORDER, ID_DRY_SAYS] do
      FRec.Add(Id, True, 'SKIP: a run of some areas and no ' + Lacks + ' of this checkout; the whole battery checks it');
    CheckWrongVersion;
    Exit;
  end;
  FRec.Add(ID_DRY_EXIT, R.ExitCode = 0, R.Detail);
  var All: Boolean:= True;
  var Ordered: Boolean:= True;
  var Last: Integer:= -1;
  var Places: string:= '';
  for var S: string in STEPS do
  begin
    var At: Integer:= R.Text.IndexOf(S);
    All:= All and (At >= 0);
    Ordered:= Ordered and (At >= Last);
    Last:= At;
    Places:= Places + IntToStr(At) + ',';
  end;
  FRec.Add(ID_DRY_ALL, All, Places);
  FRec.Add(ID_DRY_ORDER, All and Ordered, Places);
  FRec.Add(ID_DRY_SAYS, TPsSubject.Match(R.Text, 'DRY RUN') and TPsSubject.Match(R.Text, 'feature pages: current'), R.Detail);
  CheckWrongVersion;
end;

procedure TDLPz29PublishReleaseTest.CheckWrongVersion;
begin
  var R: TStubRun:= RunScript(TDLPaths.Repo(ORCHESTRATOR), ['-Version', '0.0.1-alpha', '-DryRun']);
  FRec.Add(ID_VERSION, (R.ExitCode = 1) and TPsSubject.Match(R.Text, 'DRAGLINT_VERSION'), R.Detail);
end;

procedure TDLPz29PublishReleaseTest.CheckStubRuns;
begin
  NewStubTree('stub-ok');
  var Engine: string:= TTwinKit.HashOf(FFx.P('stub-ok\' + STUB_ENGINE));
  var R: TStubRun:= RunStub('stub-ok', []);
  FRec.Add(ID_STUB_ALL, (R.ExitCode = 0) and (R.Steps = 'build,gate,manual,battery,wiki,installer'), R.Detail);
  FRec.Add(ID_STUB_ONCE, C4Occ(',' + R.Steps + ',', ',manual,') = 1, R.Detail);
  FRec.Add(ID_STUB_ENGINE, (R.Text <> '') and (R.EngineHash = Engine) and not TPsSubject.Match(R.Text, '\.zip') and not TPsSubject.Match(R.Text, 'pack-lint-release'), R.Detail);
  NewStubTree('stub-dry');
  R:= RunStub('stub-dry', ['-DryRun']);
  FRec.Add(ID_DRY_ONLY, (R.ExitCode = 0) and (R.Steps = 'gate') and (R.EngineHash = Engine), R.Detail);
end;

procedure TDLPz29PublishReleaseTest.CheckStubStops;
begin
  NewStubTree('stub-gate');
  Put('stub-gate\fail-gate', 'x'#10);
  var R: TStubRun:= RunStub('stub-gate', []);
  FRec.Add(ID_GATE_STOP, (R.ExitCode = 1) and (R.Steps = 'build,gate') and TPsSubject.Match(R.Text, 'STOP at step 2'), R.Detail);
  R:= RunStub('stub-gate', ['-DryRun']);
  FRec.Add(ID_GATE_DRY, (R.ExitCode = 1) and TPsSubject.Match(R.Text, 'STOP at step 2') and not TPsSubject.Match(R.Text, 'step 3/7'), R.Detail);
  NewStubTree('stub-installer');
  var Engine: string:= TTwinKit.HashOf(FFx.P('stub-installer\' + STUB_ENGINE));
  Put('stub-installer\fail-installer', 'x'#10);
  R:= RunStub('stub-installer', ['-SkipBuild', '-SkipBattery']);
  FRec.Add(ID_INST_STOP, (R.ExitCode = 1) and TPsSubject.Match(R.Text, 'STOP at step 6') and (R.EngineHash = Engine), R.Detail);
  FRec.Add(ID_SKIPS, R.Steps = 'gate,manual,wiki,installer', R.Detail);
end;

procedure TDLPz29PublishReleaseTest.CheckPlainVersion;
begin
  NewStubTree('stub-plain');
  Put('stub-plain\' + MODEL, 'const DRAGLINT_VERSION = ''2.0.0'';'#10);
  Put('stub-plain\CHANGELOG.md', '# Changelog'#10#10'## v2.0.0-alpha'#10#10'- stub'#10);
  var R: TStubRun:= RunStub('stub-plain', ['-DryRun'], '2.0.0');
  FRec.Add(ID_HEADING, (R.ExitCode = 1) and TPsSubject.Match(R.Text, 'no ''## v2\.0\.0'' heading'), R.Detail);
  Put('stub-plain\CHANGELOG.md', '# Changelog'#10#10'## v2.0.0 -- 2026-12-21'#10#10'- stub'#10);
  R:= RunStub('stub-plain', ['-DryRun'], '2.0.0');
  FRec.Add(ID_HEADING_OK, (R.ExitCode = 0) and TPsSubject.Match(R.Text, 'drag-lint-setup-2\.0\.0\.exe'), R.Detail);
end;

{ The two real scripts beside a stub gate. The pack stages into C:\TEMP\rel-<version>, so the version carries this process id. }
procedure TDLPz29PublishReleaseTest.CheckGates;
begin
  Put('gates\' + GATE, 'if (Test-Path -LiteralPath ' + TPsSubject.Quote(FFx.P('gates\fail-gate')) + ') { Write-Host ''feature pages: 1 output(s) would change''; exit 1 }'#10 +
    'Write-Host ''feature pages: current''; exit 0'#10);
  Put('gates\' + PACK, '');
  TDLTemp.EnsureDir(FFx.P('gates\tools\lib'));
  for var F: string in [WIKI, 'tools\lib\WorkTemp.ps1', PACK, 'build\VcRuntime.ps1', 'build\PeImports.ps1', 'build\PipeModLayout.ps1'] do
    TFile.Copy(TDLPaths.Repo(F), FFx.P('gates\' + F), True);
  Put('gates\docs\wiki\Home.md', '# stub'#10);
  Put('gates\WWW\help\dl\index.json', '[]'#10);
  { the pack names its inputs and looks for them before it stages: a stub per row of its own list }
  for var M: TMatch in TRegEx.Matches(TFile.ReadAllText(FFx.P('gates\' + PACK)), 'Rel = ''([^'']+\.exe)''') do
    Put('gates\' + M.Groups[1].Value, 'stub'#10);
  Put('gates\src\cli\Win64\Debug\drag-lint.exe', 'stub'#10);
  var WikiWork: string:= FFx.P('wiki-work');
  var WikiArgs: TArray<string>:= ['-Repo', FFx.P('no-such-wiki-repo.git'), '-Work', WikiWork];   { a local repository that is not there: a clone can only fail }
  var PackVersion: string:= 'zz-pz29-' + IntToStr(GetCurrentProcessId);
  var PackArgs: TArray<string>:= ['-Version', PackVersion, '-SkipBuild'];
  var Staged: string:= 'C:\TEMP\rel-' + PackVersion;   // dl-hyg:ok the pack script stages into this fixed folder; it is deleted below
  try
    Put('gates\fail-gate', 'x'#10);
    var R: TStubRun:= RunScript(FFx.P('gates\' + WIKI), WikiArgs);
    FRec.Add(ID_WIKI_STALE, (R.ExitCode = 1) and TPsSubject.Match(R.Text, 'generated pages are not current') and not TPsSubject.Match(R.Text, 'cloning') and
      not TDirectory.Exists(WikiWork), R.Detail);
    R:= RunScript(FFx.P('gates\' + PACK), PackArgs);
    FRec.Add(ID_PACK_STALE, (R.ExitCode = 1) and TPsSubject.Match(R.Text, 'PACK REFUSED') and not TDirectory.Exists(Staged), R.Detail);
    TFile.Delete(FFx.P('gates\fail-gate'));
    R:= RunScript(FFx.P('gates\' + WIKI), WikiArgs);
    FRec.Add(ID_WIKI_OK, TPsSubject.Match(R.Text, 'cloning the wiki repo') and not TPsSubject.Match(R.Text, 'generated pages are not current'), R.Detail);
    R:= RunScript(FFx.P('gates\' + PACK), PackArgs);
    FRec.Add(ID_PACK_OK, TPsSubject.Match(R.Text, '-SkipBuild: staging') and not TPsSubject.Match(R.Text, 'PACK REFUSED'), R.Detail);
  finally
    TDLTemp.DeleteTree(Staged);
  end;
end;

procedure TDLPz29PublishReleaseTest.CheckTexts;
begin
  var Text: string:= TFile.ReadAllText(TDLPaths.Repo(WIKI));
  FRec.Add(ID_WIKI_TEXT, TPsSubject.Match(Text, 'featuregen-gate\.ps1') and (Text.IndexOf('featuregen-gate.ps1') < Text.IndexOf('git clone')));
  Text:= TFile.ReadAllText(TDLPaths.Repo(PACK));
  var Code: string:= TRegEx.Replace(TRegEx.Replace(Text, '<#.*?#>', '', [roSingleLine]), '^\s*#.*$', '', [roMultiLine]);   { the calls, not the comments that name them }
  var GateAt: Integer:= Code.IndexOf('featuregen-gate.ps1"');
  FRec.Add(ID_PACK_TEXT, (GateAt >= 0) and (GateAt < Code.IndexOf('msbuild /t:Build')), 'gate at ' + IntToStr(GateAt));
  Text:= TFile.ReadAllText(TDLPaths.Repo(ORCHESTRATOR));
  FRec.Add(ID_STEP6, TPsSubject.Match(Text, 'installer\\Build-Installer\.ps1') and not TPsSubject.Match(Text, 'Invoke-WithEngineBackup') and
    not TRegEx.IsMatch(Text, '^\s*Invoke-Step[^\r\n]*pack-lint-release', [roIgnoreCase, roMultiLine]));
  FRec.Add(ID_PLUGIN, TPsSubject.Match(Text, '\[switch\]\$BuildPlugin'));
end;

procedure TDLPz29PublishReleaseTest.CheckMissingTool;
begin
  var Script: string:= TDLPaths.Repo(GATE);
  FRec.Add(ID_GATE_FILE, TFile.Exists(Script), Script);
  var NoTool: string:= FFx.P('no-such-featuregen.exe');
  var Saved: string:= GetEnvironmentVariable(FEATUREGEN_ENV);
  TT2i.SetEnv(FEATUREGEN_ENV, NoTool);
  try
    var R: TStubRun:= RunScript(Script, ['-Repo', TDLPaths.RepoRoot]);
    FRec.Add(ID_NO_TOOL, (R.ExitCode = 1) and R.Text.Contains(NoTool), R.Detail);
  finally
    TT2i.SetEnv(FEATUREGEN_ENV, Saved);
  end;
end;

procedure TDLPz29PublishReleaseTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FRec.Add(ID_LIB, TFile.Exists(TDLPaths.Repo(GUARD_LIB)), TDLPaths.Repo(GUARD_LIB));
  FRec.Add(ID_ORCH, TFile.Exists(TDLPaths.Repo(ORCHESTRATOR)), TDLPaths.Repo(ORCHESTRATOR));
  if not TFile.Exists(TDLPaths.Repo(GUARD_LIB)) or not TFile.Exists(TDLPaths.Repo(ORCHESTRATOR)) then
    Exit;
  FFx:= TC4Fx.Create('pz29pub');
  try
    CheckBackup;
    CheckDryRun;
    CheckStubRuns;
    CheckStubStops;
    CheckPlainVersion;
    CheckGates;
    CheckTexts;
    CheckMissingTool;
  finally
    FreeAndNil(FFx);
  end;
end;

procedure TDLPz29PublishReleaseTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPz29PublishReleaseTest.Pz29PublishReleaseCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('Pz29PublishReleaseCheck', [ID_LIB, ID_ORCH, ID_UNDONE, ID_BAK_GONE, ID_THROWS, ID_SABOTAGE, ID_DRY_EXIT, ID_DRY_ALL, ID_DRY_ORDER, ID_DRY_SAYS,
    ID_VERSION, ID_STUB_ALL, ID_STUB_ONCE, ID_STUB_ENGINE, ID_GATE_STOP, ID_GATE_DRY, ID_INST_STOP, ID_SKIPS, ID_DRY_ONLY, ID_HEADING, ID_HEADING_OK, ID_WIKI_STALE,
    ID_PACK_STALE, ID_WIKI_OK, ID_PACK_OK, ID_WIKI_TEXT, ID_PACK_TEXT, ID_STEP6, ID_PLUGIN, ID_GATE_FILE, ID_NO_TOOL]);
  TDUnitX.RegisterTestFixture(TDLPz29PublishReleaseTest);

end.
