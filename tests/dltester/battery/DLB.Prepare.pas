unit DLB.Prepare;

/// <summary>Makes the untracked artifacts the battery needs, so a fresh git worktree does not fail on files that were merely never built.</summary>
/// <remarks>Port of tests\autotest\prepare_battery.ps1. An artifact that exists is left alone; an index whose last run did not finish is finished first. The ENGINE is not built here (build\build_draglint_win64.bat
/// does that); without it the artifacts it makes are reported as missing. Not thread-safe.</remarks>

interface

uses
  System.SysUtils,
  DLB.Programs;

type
  /// <summary>Options of the prepare verb.</summary>
  TDLBPrepareOptions = record
    /// <summary>Repo root.</summary>
    Repo: string;
    /// <summary>Engine that indexes; '' = this tree's build.</summary>
    Exe: string;
    /// <summary>Make every artifact again.</summary>
    Force: Boolean;
    /// <summary>Leave the two project indexes out.</summary>
    SkipSelfIndex: Boolean;
    /// <summary>Never replace an engine in third_party\dll-win64.</summary>
    KeepDeployedExe: Boolean;
    /// <summary>Only these steps (DLB_PREPARE_STEPS) or files (DLB_PREPARE_FILES); empty = everything.</summary>
    Only: TArray<string>;
  end;

  /// <summary>One preparation.</summary>
  TDLBPrepare = class  // dl:ok high-response@d821 -- REVIEWED 2026-12-24 PSINFRA26: one driver class per battery phase, RTL file and string calls make up the count
  strict private
    FOpt: TDLBPrepareOptions;
    FWork: string;
    FLastLog: string;
    FMissing: TArray<string>;
    function Repo(const pRel: string): string;
    function Wants(const pStep: string; const pFile: string = ''): Boolean;
    procedure Need(const pRel: string; const pMake: TProc);
    procedure Wrapped(const pName, pCmd: string);
    procedure Engine(const pArgs: array of string);
    procedure Artifacts;
    procedure WindowProgram(const pProgram: TDLBProgram);
    procedure GlyphChecker;
    procedure TestExes;
    procedure Inputs;
    function Unfinished(const pDb: string): Boolean;
    procedure SelfIndex;
  public
    /// <summary>A preparation with pOpt.</summary>
    /// <param name="pOpt">The options.</param>
    constructor Create(const pOpt: TDLBPrepareOptions);
    /// <summary>Makes what is missing.</summary>
    /// <returns>0 = everything is there, 1 = something is missing (named), 2 = unknown Only value.</returns>
    /// <exception cref="EDLBEngine">The engine is there but cannot start: a DLL beside it is missing.</exception>
    function Run: Integer;
    /// <summary>What the tests of some categories start and nobody has built: for a run of a few areas, which does not go through the prepare step of the battery.</summary>
    /// <param name="pAreasDir">tests\dltester\areas.</param>
    /// <param name="pCategories">The categories that run.</param>
    /// <param name="pRun">Names given with --run ('' = none): the fixtures they name count too.</param>
    /// <returns>Values for Only, sorted, each once; empty = the run needs nothing. Found in the sources: a folder that declares one of the categories, or holds a named
    /// fixture, and mentions a helper program (HELPERS) gets it.</returns>
    class function NeededBy(const pAreasDir: string; const pCategories: TArray<string>; const pRun: string): TArray<string>; static;
  end;

const
  /// <summary>Environment variable: the battery has prepared everything, so its tester run builds no helper program.</summary>
  PREPARED_ENV = 'DRAGLINT_BATTERY_PREPARED';
  /// <summary>The step that makes the indexes of the engine and of the plugin.</summary>
  STEP_SELF_INDEX = 'selfindex';
  /// <summary>The step that puts the engine of a worktree into its third_party\dll-win64.</summary>
  STEP_DEPLOYED = 'deployed';
  /// <summary>The steps Only can name.</summary>
  DLB_PREPARE_STEPS: array[0..8] of string = ('calls', 'stub', 'switch', 'console', 'viewhost', 'tools', 'glyph', STEP_SELF_INDEX, STEP_DEPLOYED);
  /// <summary>The single files Only can name besides the steps: the settings program, the rule editor, the programs of the repository tests and the data modules.</summary>
  DLB_PREPARE_FILES: array[0..8] of string = ('drag-lint-config.exe', 'ConvRulesEditor.exe', 'V164RepoFactsTests.exe', 'V164RepoDfmTests.exe', 'V164RepoLookupTests.exe',
    'V165RepoExtTests.exe', 'V165RepoExt2Tests.exe', 'dl-data-fake.exe', 'dl-data-firebird.exe');

implementation

uses
  Winapi.Windows,
  System.Generics.Collections,
  System.IOUtils,
  System.RegularExpressions,
  System.StrUtils,
  DLB.Build,
  DLB.Engine,  // dl:ok uses-global-census@0dd2 -- REVIEWED 2026-12-24 PSINFRA26: the unit owns these constants; a second copy would drift
  DLB.Inputs,
  DLB.Report,
  DLB.Spawn,
  DLT.Temp;

const
  EXIT_OK = 0;
  EXIT_MISSING = 1;
  EXIT_USAGE = 2;
  ERRORS_SHOWN = 5;
  DFM_DLL = 'tree-sitter-dfm.dll';
  CLONE = 'CLIENT-Micronite2027.sqlite';
  MSBUILD = 'msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal ';
  MODULE_PREFIX = 'dl-data-';
  DATA_MODULES: array[0..1] of string = ('dl-data-fake.exe', 'dl-data-firebird.exe');
  GLYPH_DIR = 'tests\tools\checkers\';
  DX_LIB = 'C:\Program Files (x86)\DevExpress\VCL\Library\RS37\Win64';  // dl:ok hardcoded-absolute-path@9d3d -- REVIEWED 2026-12-24 PSCLOSE26: a deliberate developer machine default of the test driver
  VERSION_UNIT = 'src\core\DRagLint.Core.Model.pas';
  TEST_EXES: array[0..4] of string = ('V164RepoFacts', 'V164RepoDfm', 'V164RepoLookup', 'V165RepoExt', 'V165RepoExt2');

procedure Say(const pLine: string);
begin
  TDLBReport.Say('[prepare] ' + pLine);
end;

constructor TDLBPrepare.Create(const pOpt: TDLBPrepareOptions);
begin
  inherited Create;
  FOpt:= pOpt;
  if FOpt.Exe = '' then FOpt.Exe:= Repo(DLB_BUILT_ENGINE);
  if not Wants(STEP_SELF_INDEX) then FOpt.SkipSelfIndex:= True;
  FWork:= TPath.Combine(TPath.GetTempPath, Format('dlb-prepare-%d-%s', [GetCurrentProcessId, TGUID.NewGuid.ToString.Substring(1, 8)]));  // dl:ok magic-literal@3947 -- REVIEWED 2027-01-01 SPACE319: 8 GUID characters: a folder no other run can have
end;

function TDLBPrepare.Repo(const pRel: string): string;  // dl:ok method-order@6fed -- REVIEWED 2026-12-24 SELFLZ26: helper bodies stand before the first caller
begin
  Result:= TPath.Combine(FOpt.Repo, pRel);
end;

function TDLBPrepare.Wants(const pStep, pFile: string): Boolean;
begin
  Result:= (Length(FOpt.Only) = 0) or MatchText(pStep, FOpt.Only) or (pFile <> '') and MatchText(pFile, FOpt.Only);
end;

procedure TDLBPrepare.Need(const pRel: string; const pMake: TProc);
begin
  if TFile.Exists(Repo(pRel)) and not FOpt.Force then
  begin
    Say('ok      ' + pRel);
    Exit;
  end;
  Say('building ' + pRel);
  FLastLog:= '';
  pMake();
  if TFile.Exists(Repo(pRel)) then
  begin
    Say('created ' + pRel);
    Exit;
  end;
  Say('MISSING ' + pRel);
  FMissing:= FMissing + [ExtractFileName(pRel)];
  if (FLastLog = '') or not TFile.Exists(FLastLog) then Exit;
  var Shown: Integer:= 0;
  for var L: string in TFile.ReadAllLines(FLastLog, TEncoding.ANSI) do
    if (Shown < ERRORS_SHOWN) and TRegEx.IsMatch(L, 'Error|Fatal') then  // dl:ok regex-created-in-loop@c3a2 -- REVIEWED 2026-12-24 PSINFRA26: a short log or uses list, once per build; cost is not measurable
    begin
      Say('  ' + L);
      Inc(Shown);
    end;
end;

procedure TDLBPrepare.Wrapped(const pName, pCmd: string);
begin
  FLastLog:= TDLBBuild.Run(FWork, pName, FOpt.Repo, pCmd).LogFile;
end;

procedure TDLBPrepare.Engine(const pArgs: array of string);
begin
  if not TFile.Exists(FOpt.Exe) then
  begin
    Say('  engine not built: ' + FOpt.Exe + ' (run build\build_draglint_win64.bat)');
    Exit;
  end;
  FLastLog:= TPath.Combine(FWork, 'engine.log');
  var C: TDLBChild:= TDLBChild.Create;
  try
    C.Start(FOpt.Exe, pArgs, FOpt.Repo, FLastLog, FLastLog + '.err');
    C.Wait(INFINITE);
  finally
    C.Free;
  end;
end;

procedure TDLBPrepare.Artifacts;
begin
  if Wants('calls') then
    Need('tests\calls.sqlite',
      procedure
      begin
        if TFile.Exists(FOpt.Exe) and TFile.Exists(Repo('tests\calls.sqlite')) then TFile.Delete(Repo('tests\calls.sqlite'));  // dl:ok stat-gated-destructive@9618 -- REVIEWED 2026-12-24 PSINFRA26: scratch or build output of this run; a false stat only leaves a file that the next run replaces
        Engine(['index', Repo('tests\fixtures\Calls.pas'), '--db', Repo('tests\calls.sqlite')]);
      end);
  if Wants('stub') then
    Need('tests\autotest\fixtures\lspproxy\Win64\Debug\LspStubServer.exe',
      procedure
      begin
        var Src: string:= Repo('tests\autotest\fixtures\lspproxy');
        var Dcu: string:= TPath.Combine(FWork, 'dcu-stub');
        TDirectory.CreateDirectory(TPath.Combine(Src, 'Win64\Debug'));
        TDirectory.CreateDirectory(Dcu);
        Wrapped('stub', Format('dcc64 -NU"%s" -E"%s\Win64\Debug" -U"%s" "%s\LspStubServer.dpr"', [Dcu, Src, Src, Src]));
      end);
  if Wants('switch') then
    Need('src\tools\lsp-switch\Win64\Debug\drag-lint-switch.exe',
      procedure
      begin
        Wrapped('switch', MSBUILD + 'src\tools\lsp-switch\drag-lint-switch.dproj');
      end);
  if Wants('console') then WindowProgram(TDLBProgram.Console);
  if Wants('viewhost') then WindowProgram(TDLBProgram.ViewHost);
  for var Tool: TDLBProgram in TDLBProgram.Tools(TDirectory.Exists(DX_LIB)) do
    if Wants('tools', Tool.Name) then WindowProgram(Tool);
  if Wants('glyph') then GlyphChecker;
end;

{ Built once, here: shards that each ran the batch file wrote the same exe, or met one that another shard had started. }
procedure TDLBPrepare.WindowProgram(const pProgram: TDLBProgram);
begin
  if pProgram.Flag <> '' then SetEnvironmentVariable(PChar(pProgram.Flag), nil); { set, the batch file would keep the exe that has to go }
  var Reason: string:= pProgram.Stale(FOpt.Repo);
  if (Reason <> '') and TFile.Exists(pProgram.Path(FOpt.Repo)) then
  begin
    Say('stale   ' + Reason);
    TFile.Delete(pProgram.Path(FOpt.Repo));
  end;
  var Bat: string:= Repo(pProgram.Bat);
  Need(pProgram.Exe,
    procedure
    begin
      Wrapped(ChangeFileExt(pProgram.Name, ''), if SameText(ExtractFileExt(Bat), '.dproj') then MSBUILD + pProgram.Bat else 'call "' + Bat + '"');
    end);
  if (pProgram.Flag <> '') and (pProgram.Stale(FOpt.Repo) = '') then SetEnvironmentVariable(PChar(pProgram.Flag), '1'); { the runners and shards inherit it }
end;

{ Reads converted glyphs with the real DevExpress classes, so it exists only where DevExpress is installed. }
procedure TDLBPrepare.GlyphChecker;
const
  CHECKER = 'GlyphDecodeCheck';
begin
  if not TDirectory.Exists(DX_LIB) then
  begin
    Say(Format('MISSING-INPUT %s.exe: no DevExpress in %s (the glyph decode checks will SKIP)', [CHECKER, DX_LIB]));
    Exit;
  end;
  var Source: string:= Repo(GLYPH_DIR + CHECKER + '.dpr');
  var OutDir: string:= Repo(GLYPH_DIR + 'Win64\Debug');
  var Built: string:= TPath.Combine(OutDir, CHECKER + '.exe');
  if TFile.Exists(Built) and (TFile.GetLastWriteTimeUtc(Built) < TFile.GetLastWriteTimeUtc(Source)) then
  begin
    Say('stale   ' + ExtractFileName(Built));
    TFile.Delete(Built);
  end;
  Need(GLYPH_DIR + 'Win64\Debug\' + CHECKER + '.exe',
    procedure
    begin
      var Dcu: string:= TPath.Combine(FWork, 'dcu-glyph');
      TDirectory.CreateDirectory(OutDir);
      TDirectory.CreateDirectory(Dcu);
      Wrapped('glyph', Format('dcc64 -Q -B -NSSystem;Vcl;Winapi;System.Win;Vcl.Imaging -NU"%s" -E"%s" -U"%s" -R"%s" "%s"', [Dcu, OutDir, DX_LIB, DX_LIB, Source]));
    end);
end;
procedure TDLBPrepare.TestExes;
begin
  for var Name: string in TEST_EXES do
  begin
    if not Wants('', Name + 'Tests.exe') then Continue;
    var Bat: string:= Format('build\_build_%s_%s_tests_local.bat', [Copy(Name, 1, Length('V164')).ToLower, Name.Substring(Length('V164')).ToLower]);
    Need(Format('tests\%sTests.exe', [Name]),
      procedure
      begin
        Wrapped(Name, 'call "' + Repo(Bat) + '"');
      end);
  end;
  { the data modules the import-fields and ORM tests copy (v240fieldimp24, v260fieldimp26, v260intorm26) }
  for var Module: string in DATA_MODULES do
  begin
    if not Wants('', Module) then Continue;
    var Kind: string:= ChangeFileExt(Module, '').Substring(Length(MODULE_PREFIX));
    var Dir: string:= 'src\tools\data-modules\' + Kind;
    var Built: string:= Repo(Dir + '\Win64\Debug\' + Module);
    { a module carries the engine's version and the engine refuses another one (E_MODULE_VERSION): one built before a bump goes }
    if TFile.Exists(Built) and (TFile.GetLastWriteTime(Built) < TFile.GetLastWriteTime(Repo(VERSION_UNIT))) then
    begin
      Say('stale   ' + Module);
      TFile.Delete(Built);
    end;
    Need(Dir + '\Win64\Debug\' + Module,
      procedure
      begin
        Wrapped(Kind, Format('call "%s\build_%s.bat"', [Repo(Dir), Kind]));
      end);
  end;
  if Length(FOpt.Only) > 0 then Exit;
  for var Exe: string in ['DLTester1.exe', 'stub-engine.exe'] do { an older build can lack the second one }
    Need('tests\dltester\Win64\Debug\' + Exe,
      procedure
      begin
        TDLBBuild.Build(TDLBBuildOptions.Defaults(FOpt.Repo)); { Need reports the missing exe }
      end);
end;

{ Optional data a twin skips without. A source that is not there is no error of this step: the battery lists it as INPUT-MISSING. }
procedure TDLBPrepare.Inputs;  // dl:ok method-could-be-static@a663 -- REVIEWED 2026-12-24 PSINFRA26: one of the prepare steps, called like its siblings
begin
  var Root: string:= TDLBInputs.InputsRoot;
  TDirectory.CreateDirectory(Root);
  var Old: string:= GetEnvironmentVariable('DRAGLINT_OLD_EXE');
  if Old <> '' then Old:= TPath.Combine(ExtractFileDir(Old), DFM_DLL);
  if TFile.Exists(TPath.Combine(Root, DFM_DLL)) then Say('ok      input old ' + DFM_DLL)
  else if TFile.Exists(Old) then
  begin
    TFile.Copy(Old, TPath.Combine(Root, DFM_DLL));
    Say('created input old ' + DFM_DLL + ' (from beside DRAGLINT_OLD_EXE)');
  end
  else Say('MISSING-INPUT old ' + DFM_DLL + ': no previous-release engine (DRAGLINT_OLD_EXE) to copy it from (grammar A/B twin will SKIP)');
  if TFile.Exists(TPath.Combine(Root, CLONE)) then Say('ok      input ' + CLONE)
  else Say(Format('MISSING-INPUT %s: owner-supplied frozen clone, put it in %s (checks that need it will SKIP)', [CLONE, Root]));
end;

{ True when a run of the index was cut off, or when it cannot be read: it answers, but short. The engine keeps the mark in the file. }
function TDLBPrepare.Unfinished(const pDb: string): Boolean;
begin
  if not (TFile.Exists(FOpt.Exe) and TFile.Exists(pDb)) then Exit(False);
  Engine(['info', '--db', pDb, '--json']);
  Result:= TRegEx.IsMatch(TDLBChild.ReadLog(FLastLog), '"incomplete"\s*:\s*true|"verdict"\s*:\s*"unreadable"');
end;

procedure TDLBPrepare.SelfIndex;
const
  CLI_DB = 'src\cli\_D-RAG\drag-lint.sqlite';
  PLUGIN_DB = 'src\delphi-plugin\_D-RAG\dclDragLintWizard.sqlite';
begin
  var Make: TProc:= procedure
  begin
    TDirectory.CreateDirectory(ExtractFileDir(Repo(CLI_DB)));
    Engine(['index', '--project', Repo('src\cli\drag-lint.dproj'), '--db', Repo(CLI_DB)]);
  end;
  if not FOpt.Force and Unfinished(Repo(CLI_DB)) then
  begin
    Say('cut off ' + CLI_DB + ': its last index run did not finish, it goes on now');
    Make();
  end;
  Need(CLI_DB, Make);
  { refreshed on EVERY run, incrementally: with a stale index the menu guard refuses }
  Say('refreshing ' + PLUGIN_DB + ' (plugin self-index, incremental)');
  TDirectory.CreateDirectory(ExtractFileDir(Repo(PLUGIN_DB)));
  Engine(['index', '--project', Repo('src\delphi-plugin\dclDragLintWizard.dproj'), '--db', Repo(PLUGIN_DB)]);
  if not TFile.Exists(Repo(PLUGIN_DB)) then
  begin
    Say('MISSING plugin self-index');
    FMissing:= FMissing + ['plugin self-index'];
  end;
  for var Db: string in [CLI_DB, PLUGIN_DB] do
    if Unfinished(Repo(Db)) then
    begin
      Say('NOT WHOLE ' + Db + ': the index run did not finish');
      FMissing:= FMissing + [ExtractFileName(Db) + ' (not whole)'];
    end;
end;

{ A folder of an area is read as one text: the program is often named in a common unit beside the tests. }
class function TDLBPrepare.NeededBy(const pAreasDir: string; const pCategories: TArray<string>; const pRun: string): TArray<string>;
type
  THelper = record
    Mention, Make: string;
  end;
const
  HELPERS: array[0..13] of THelper = (
    (Mention: 'LspStubServer'; Make: 'stub'), (Mention: 'DLT.LspProxy'; Make: 'stub'), (Mention: 'drag-lint-switch.exe'; Make: 'switch'), (Mention: 'calls.sqlite'; Make: 'calls'),
    (Mention: 'GlyphDecodeCheck.exe'; Make: 'glyph'), (Mention: 'DLT.V290pszero29.PublishRelease'; Make: STEP_DEPLOYED),
    (Mention: 'drag-lint-config.exe'; Make: 'drag-lint-config.exe'), (Mention: 'ConvRulesEditor.exe'; Make: 'ConvRulesEditor.exe'),
    (Mention: 'V164RepoFactsTests.exe'; Make: 'V164RepoFactsTests.exe'), (Mention: 'V165RepoExtTests.exe'; Make: 'V165RepoExtTests.exe'),
    (Mention: 'V165RepoExt2Tests.exe'; Make: 'V165RepoExt2Tests.exe'), (Mention: 'V164RepoLookupTests.exe'; Make: 'V164RepoLookupTests.exe'),
    (Mention: 'dl-data-fake'; Make: 'dl-data-fake.exe'), (Mention: 'dl-data-firebird'; Make: 'dl-data-firebird.exe'));
begin
  Result:= nil;
  var Fixtures: TArray<string>:= nil;
  for var Item: string in pRun.Split([','], TStringSplitOptions.ExcludeEmpty) do Fixtures:= Fixtures + Item.Trim.Split(['.']);
  for var Dir: string in TDirectory.GetDirectories(pAreasDir) do
  begin
    var Texts: TArray<string>:= nil;
    for var F: string in TDirectory.GetFiles(Dir, '*.pas') do Texts:= Texts + [TFile.ReadAllText(F, TEncoding.ANSI)];
    var Text: string:= string.Join(#10, Texts);
    var Runs: Boolean:= False;
    for var C: string in pCategories do Runs:= Runs or ContainsText(Text, Format('[Category(''%s'')]', [C]));
    for var N: string in Fixtures do Runs:= Runs or ContainsText(Text, '  ' + N + ' = class');
    if not Runs then Continue;
    for var H: THelper in HELPERS do
      if ContainsText(Text, H.Mention) and not MatchText(H.Make, Result) then Result:= Result + [H.Make];
  end;
  TArray.Sort<string>(Result);
end;

function TDLBPrepare.Run: Integer;
begin
  for var S: string in FOpt.Only do
    if not MatchText(S, DLB_PREPARE_STEPS) and not MatchText(S, DLB_PREPARE_FILES) then
    begin
      Say('--only: unknown step ' + S + ' (' + string.Join(', ', DLB_PREPARE_STEPS) + ', ' + string.Join(', ', DLB_PREPARE_FILES) + ')');
      Exit(EXIT_USAGE);
    end;
  TDLBEngine.NoErrorPopup;
  TDirectory.CreateDirectory(FWork);
  try
    TDLBEngine.InitBuildOutput(FOpt.Exe, FOpt.Repo);
    if TFile.Exists(FOpt.Exe) then
    begin
      var Lacks: TArray<string>:= TDLBEngine.MissingCompanions(FOpt.Exe);
      if Length(Lacks) > 0 then raise EDLBEngine.CreateFmt('%s cannot start: missing beside it: %s', [FOpt.Exe, string.Join(', ', Lacks)]);
    end;
    if Wants(STEP_DEPLOYED) and TDLBEngine.StageDeployed(FOpt.Repo, FOpt.KeepDeployedExe) then Say('staged this tree''s engine into third_party\dll-win64');
    Artifacts;
    TestExes;
    if Length(FOpt.Only) = 0 then Inputs;
    if not FOpt.SkipSelfIndex then SelfIndex;
  finally
    if not TDLTemp.DeleteTree(FWork) then Say('left behind: ' + FWork);
  end;
  if Length(FMissing) = 0 then
  begin
    Say('all battery prerequisites present');
    Exit(EXIT_OK);
  end;
  Say('MISSING: ' + string.Join(', ', FMissing) + ' -- guards that need them will fail');
  Result:= EXIT_MISSING;
end;

end.
