unit DLT.T4e4.ReleasePackPayloadGuard;

/// <summary>Twin of run_release_pack_payload_guard.ps1: everything build\pack-lint-release.ps1 claims to ship must EXIST in the repo, the component converter (and the offline help list, and the setup's [Files] entries in installer\drag-lint.iss) must still be in the payload, and featuregen (a developer tool) must not be. A STATIC read of the pack script, the installer script and the repo tree; nothing is built, staged or packed.</summary>
/// <remarks>One test per runner Check; the ids follow the runner's PASS lines. The per-path checks of check 1 and the per-file checks of convrules\vendor are built from the pack script text and the vendor folder at registration time (TDLPaths.Repo), so a new `Join-Path $repo "..."` line or a new vendor file is a new test id the day it appears. The twin never runs build_draglint_win64.bat, pack-lint-release.ps1 or stage-engine.ps1: it only reads them. Category t4e4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_release_pack_payload_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e4')]
  TDLT4e4ReleasePackPayloadGuardTest = class
  strict private
    FRec: TC4Rec;
    /// <summary>Check 6 (v170 CONSOLE-S2D): the DL Console pair ships in the zip, the normal build and the setup. Static reads only; the PS runner's run-time staging checks (spawning stage-installer-engine.ps1 on a fixture) are not twinned.</summary>
    procedure CheckConsole(const pText: string; const pIss: TArray<string>);
    /// <summary>Check 7 (RELRECIPE26, owner 2026-12-23): the setup and the win64 zip hold the SAME end-user programs, and the engine is 64-bit, the Paradox module 32-bit. Static reads of the pack script, the .iss, Build-Installer, the staging script and the module layout; each program has its own id, and a positive control drops one entry.</summary>
    /// <param name="pText">Text of build\pack-lint-release.ps1.</param>
    /// <param name="pIss">Lines of installer\drag-lint.iss.</param>
    procedure CheckProgramSet(const pText: string; const pIss: TArray<string>);
    /// <summary>Check 8 (2.6): a rule file 2.5.0 shipped and this version does not ship has its own [InstallDelete] line, else an upgrade leaves the old copy and the engine loads it. Never a wildcard, never a file that still ships: the folder may hold the user's own rules.</summary>
    /// <param name="pIss">Lines of installer\drag-lint.iss.</param>
    procedure CheckRetiredRules(const pIss: TArray<string>);
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ReleasePackPayloadGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  System.Classes;


type
  /// <summary>One required substring of the pack script (check 2).</summary>
  TNeed = record
    What: string;
    Needle: string;
  end;

  /// <summary>One [Files] line of the installer script (check 5).</summary>
  TIssLine = record
    What: string;
    Rx: string;
  end;

const
  PACK_REL = 'build\pack-lint-release.ps1';
  ISS_REL = 'installer\drag-lint.iss';
  NEEDS: array[0..6] of TNeed = (
    (What: 'the editor exe is copied'; Needle: 'ConvRulesEditor.exe") $stg'),
    (What: 'the editor is built by the pack'; Needle: '_build_convrules_editor_local.bat'),
    (What: 'the editor build is gated'; Needle: 'BUILD_EXITCODE=0'),
    (What: 'the editor manual is copied'; Needle: 'convrules-editor-manual.md'),
    (What: 'the DSL reference is copied'; Needle: 'convrules-dsl.md'),
    (What: 'the starter rule books are copied'; Needle: 'convrules\sample.rules'),
    (What: 'casts.castlib is copied'; Needle: 'casts.castlib'));
  SETUP: array[0..6] of TIssLine = (
    (What: 'casts.castlib beside the engine'; Rx: '^Source: "\{#CastLib\}";\s+DestDir: "\{app\}\\bin";\s+Components: core;'),
    (What: 'sample.rules'; Rx: '^Source: "\{#Books\}\\sample\.rules";\s+DestDir: "\{app\}\\bin\\convrules";'),
    (What: 'BDE-to-FireDAC.rules'; Rx: '^Source: "\{#Books\}\\BDE-to-FireDAC\.rules";\s+DestDir: "\{app\}\\bin\\convrules";'),
    (What: 'vendor\FireDAC_Migrate_BDE.rules'; Rx: '^Source: "\{#Books\}\\vendor\\FireDAC_Migrate_BDE\.rules";\s+DestDir: "\{app\}\\bin\\convrules\\vendor";'),
    (What: 'vendor\FireDAC_Rename_Units.rules'; Rx: '^Source: "\{#Books\}\\vendor\\FireDAC_Rename_Units\.rules";\s+DestDir: "\{app\}\\bin\\convrules\\vendor";'),
    (What: 'vendor\README.md'; Rx: '^Source: "\{#Books\}\\vendor\\README\.md";\s+DestDir: "\{app\}\\bin\\convrules\\vendor";'),
    (What: 'help\dl\index.json beside the engine'; Rx: '^Source: "\{#HelpIndex\}";\s+DestDir: "\{app\}\\bin\\help\\dl";\s+DestName: "index\.json"'));
  BOOK_COUNT = 5;
  ID_NOT_SHIPPED = 'convrules-catalog.index is NOT shipped';
  ID_NO_EXE = 'build\pack-lint-release.ps1 does not name featuregen.exe';
  ID_NO_COPY = 'build\pack-lint-release.ps1 does not copy src\tools\featuregen';
  ID_GATE = 'the pack script runs the gate, which is where featuregen is called';
  ID_HELP_SRC = 'WWW\help\dl\index.json is copied';
  ID_HELP_DST = '... into <stage>\help\dl\index.json';
  ID_KEEP = 'every book has KeepEditedBook (upgrade keeps an edited copy)';
  ID_RELEASE = 'every book has a ReleaseBook (uninstall keeps an edited copy)';
  ID_UNINSTALL = 'uninstall calls ReleaseBooks before the files go';
  ID_CONTROL = 'control: without its line the castlib check fails';
  BI_REL = 'installer\Build-Installer.ps1';
  STAGE_REL = 'build\stage-installer-engine.ps1';
  NORM_REL = 'build\build_draglint_win64.bat';
  STAGE_MIN_FILES = 14;
  CONSOLE_SETUP: array[0..3] of TIssLine = (
    (What: 'dl-console.exe'; Rx: '^Source: "\{#EngineDir\}\\dl-console\.exe";\s+DestDir: "\{app\}\\bin";\s+Components: console;'),
    (What: 'console-commands.json'; Rx: '^Source: "\{#EngineDir\}\\console-commands\.json";\s+DestDir: "\{app\}\\bin";\s+Components: console;'),
    (What: 'the console component'; Rx: '^Name: "console";\s+Description: "DL Console'),
    (What: 'a Start menu entry'; Rx: '^Name: "\{group\}\\DL Console";\s+Filename: "\{app\}\\bin\\dl-console\.exe";.*Components: console'));
  ID_C_RELEASE = 'pack builds the console Release';
  ID_C_STAGE = 'pack stages dl-console.exe beside the engine';
  ID_C_EXE = 'pack copies dl-console.exe into the zip';
  ID_C_JSON = 'pack copies console-commands.json into the zip';
  ID_C_NEED_EXE = 'pack REQUIRES dl-console.exe in the finished zip';
  ID_C_NEED_JSON = 'pack REQUIRES console-commands.json in the zip';
  ID_C_NORM = 'normal build stages dl-console.exe + the json';
  ID_C_ICONS = 'the Start menu line sits in an [Icons] section';
  ID_C_BI_NEEDS = 'Build-Installer needs dl-console.exe + the json';
  ID_C_BI_IMPORTS = 'Build-Installer checks dl-console.exe imports';
  ID_C_STAGE_BOTH = 'stage-installer-engine copies both';
  ID_C_CONTROL = 'control: without its line the Start menu check fails';
  ID_C_LIST = 'the staging script lists the console files';
  ID_F_ZIP = 'pack REQUIRES the method formatter with its licence and source in the zip';
  ID_F_SETUP = 'the setup carries the method formatter with its licences and source';
  /// <summary>Every end-user program (and the console data file) that BOTH the setup and the win64 zip must hold. Owner 2026-12-23; DragLintGraphViewer.exe is the older viewer drag_lint_graph.exe replaces and is deliberately absent.</summary>
  PROGRAMS: array[0..11] of string = ('drag-lint.exe', 'drag-lint-config.exe', 'drag-lint-switch.exe', 'drag-lint-open.exe', 'drag-lint-view.exe',
    'dl-console.exe', 'console-commands.json', 'dl-project-setup.exe', 'drag_lint_graph.exe', 'ConvRulesEditor.exe', 'dl-field-repo.exe', 'dl-field-repo-std.exe');
  { Programs the staging script copies from the engine folder by name; the others reach the setup another way (the engine exe is swapped in, the field repo comes from ToolsDir). }
  NOT_IN_STAGE_LIST: array[0..2] of string = ('drag-lint.exe', 'dl-field-repo.exe', 'dl-field-repo-std.exe');
  ID_P_BITS_ZIP = 'the pack reads the engine (64-bit) and the Paradox module (32-bit) bitness from the finished zip';
  ID_P_BITS_LAYOUT = 'the module layout pins paradox to modules\x86 as x86 and the others as x64';
  ID_P_BITS_SETUP = 'the setup folder is checked with the layout and ships modules\* with its subfolders';
  ID_P_CONTROL = 'control: the parity check fails when the zip need-list drops one program';
  RULES_250_REL = 'tests\dltester\areas\t4e4\rules-shipped-2.5.0.txt';
  RULES_250_COUNT = 330;
  ID_R_LIST = 'the frozen list of 2.5.0 rule files is complete';
  ID_R_RETIRED = 'setup deletes every rule file 2.5.0 shipped and this version does not';
  ID_R_EXACT = 'setup deletes no wildcard and no rule file that still ships';
  ID_R_CONTROL = 'control: without its line the retired rule file is named';

function ConsoleSetupId(const pWhat: string): string;
begin
  Result:= 'setup has ' + pWhat;
end;

/// <summary>The runner's literal `Join-Path $repo "..."` paths of the pack script that check 1 looks at, sorted and unique, with the run-time ones (a $ in them, or an .exe) dropped. The WWW\ ones stay in the list when the local WWW repo is absent: their check says SKIP (a check that came and went with an untracked folder made the check list red).</summary>
function PackPaths: TArray<string>;
begin
  Result:= nil;
  var Names: TStringList:= TStringList.Create;
  try
    Names.Sorted:= True;
    Names.Duplicates:= dupIgnore;
    Names.CaseSensitive:= False;
    for var M: TMatch in TRegEx.Matches(TFile.ReadAllText(TDLPaths.Repo(PACK_REL)), 'Join-Path\s+\$repo\s+"([^"]+)"') do
      Names.Add(M.Groups[1].Value);
    for var P: string in Names do
      if not ContainsStr(P, '$') and not P.EndsWith('.exe', True) then
        Result:= Result + [P];
  finally
    Names.Free;
  end;
end;

function PathId(const pPath: string): string;
begin
  Result:= pPath + (if ContainsStr(pPath, '*') or ContainsStr(pPath, '?') then ' matches at least one file' else ' exists');
end;

function VendorFiles: TArray<string>;
begin
  Result:= nil;
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('convrules\vendor')) do
    Result:= Result + [ExtractFileName(F)];
end;

function VendorId(const pName: string): string;
begin
  Result:= 'setup names convrules\vendor\' + pName;
end;

function SetupId(const pWhat: string): string;
begin
  Result:= 'setup ships ' + pWhat;
end;

function IssHits(const pLines: TArray<string>; const pRx: string): Integer;
begin
  Result:= 0;
  for var L: string in pLines do
    if TRegEx.IsMatch(L, pRx, [roIgnoreCase]) then
      Inc(Result);
end;

/// <summary>The quoted names of the `$files = @(...)` list of build\stage-installer-engine.ps1.</summary>
function StageNames(const pStage: string): TArray<string>;
begin
  Result:= nil;
  var L: TMatch:= TRegEx.Match(pStage, '\$files\s*=\s*@\((.*?)\)\s*\r?\n', [roSingleLine]);
  if L.Success then
    for var M: TMatch in TRegEx.Matches(L.Groups[1].Value, '''([^'']+)''') do
      Result:= Result + [M.Groups[1].Value];
end;

function HasName(const pNames: TArray<string>; const pName: string): Boolean;
begin
  Result:= False;
  for var N: string in pNames do
    if SameText(N, pName) then
      Exit(True);
end;

function ProgramId(const pName: string): string;
begin
  Result:= 'program set: ' + pName + ' is in the zip, the setup and the installer inputs';
end;

/// <summary>The quoted names the pack script requires in the finished win64 zip (the exe list and the data-file list).</summary>
function ZipNeedNames(const pText: string): TArray<string>;
begin
  Result:= nil;
  for var L: TMatch in TRegEx.Matches(pText, 'foreach \(\$(need|data) in (''[^)]*'')\)') do
    for var M: TMatch in TRegEx.Matches(L.Groups[2].Value, '''([^'']+)''') do
      Result:= Result + [M.Groups[1].Value];
end;

/// <summary>True when the program is in the need-list and has an .iss [Files] source line.</summary>
function InZipAndSetup(const pName: string; const pNeed: TArray<string>; const pIss: TArray<string>): Boolean;
begin
  Result:= HasName(pNeed, pName) and (IssHits(pIss, '^Source: "[^"]*\\' + TRegEx.Escape(pName) + '";') >= 1);
end;

procedure TDLT4e4ReleasePackPayloadGuardTest.CheckProgramSet(const pText: string; const pIss: TArray<string>);
begin
  var Bi: string:= TFile.ReadAllText(TDLPaths.Repo(BI_REL));
  var Stage: string:= TFile.ReadAllText(TDLPaths.Repo(STAGE_REL));
  var Need: TArray<string>:= ZipNeedNames(pText);
  var StageList: TArray<string>:= StageNames(Stage);
  for var P: string in PROGRAMS do
  begin
    var InStage: Boolean:= HasName(StageList, P) or MatchStr(P, NOT_IN_STAGE_LIST);
    FRec.Add(ProgramId(P), InZipAndSetup(P, Need, pIss) and InStage and ContainsStr(Bi, P),
      'zip need-list=' + BoolToStr(HasName(Need, P), True) + ' setup-line=' + BoolToStr(IssHits(pIss, '^Source: "[^"]*\\' + TRegEx.Escape(P) + '";') >= 1, True) + ' stage-list=' + BoolToStr(InStage, True) + ' Build-Installer=' + BoolToStr(ContainsStr(Bi, P), True));
  end;
  FRec.Add(ID_P_BITS_ZIP, ContainsStr(pText, '@("drag-lint.exe", 64)') and ContainsStr(pText, '@("modules/x86/dl-data-paradox.exe", 32)') and ContainsStr(pText, '0x8664') and ContainsStr(pText, '0x14C'), 'the finished zip is not checked for the 64-bit engine and the 32-bit Paradox module');
  var Layout: string:= TFile.ReadAllText(TDLPaths.Repo('build\PipeModLayout.ps1'));
  FRec.Add(ID_P_BITS_LAYOUT, C4Rx(Layout, 'Kind = ''paradox'';\s+Platform = ''Win32'';\s+Machine = ''x86'';\s+Rel = ''modules\\x86\\dl-data-paradox\.exe''') and C4Rx(Layout, 'Kind = ''firebird'';\s+Platform = ''Win64'';\s+Machine = ''x64''') , 'the module layout does not pin the bitness');
  FRec.Add(ID_P_BITS_SETUP, ContainsStr(Stage, 'Test-PipeModLayout -EngineDir $full -RequireAll') and ContainsStr(Bi, 'Test-PipeModLayout -EngineDir $EngineDir -RequireAll') and (IssHits(pIss, '^Source: "\{#EngineDir\}\\modules\\\*";.*recursesubdirs') = 1), 'the setup does not check or carry modules\x86');
  var Cut: TArray<string>:= nil;
  for var N: string in Need do
    if not SameText(N, 'drag-lint-config.exe') then
      Cut:= Cut + [N];
  FRec.Add(ID_P_CONTROL, InZipAndSetup('drag-lint-config.exe', Need, pIss) and not InZipAndSetup('drag-lint-config.exe', Cut, pIss) and (Length(Cut) = Length(Need) - 1), 'the parity check cannot fail');
end;

/// <summary>The Name values of the [InstallDelete] section, lower case; a line of another form comes back as a text that no check accepts.</summary>
function InstallDeleteNames(const pIss: TArray<string>): TArray<string>;
begin
  Result:= nil;
  var InSection: Boolean:= False;
  for var L: string in pIss do
    if L.StartsWith('[') then
      InSection:= SameText(L.Trim, '[InstallDelete]')
    else if InSection and (L.Trim <> '') and not L.StartsWith(';') then
    begin
      var M: TMatch:= TRegEx.Match(L, '^Type: files;\s+Name: "([^"]+)"', [roIgnoreCase]);
      Result:= Result + [if M.Success then M.Groups[1].Value.ToLower else 'not a files line: ' + L];
    end;
end;

function RuleTarget(const pName: string): string;
begin
  Result:= '{app}\bin\rules\' + pName.ToLower;
end;

/// <summary>The files of pShipped that rules\ no longer holds and pDeletes does not name, comma separated.</summary>
function RetiredWithoutDelete(const pShipped, pDeletes: TArray<string>): string;
begin
  Result:= '';
  for var F: string in pShipped do
    if not TFile.Exists(TDLPaths.Repo('rules\' + F)) and not HasName(pDeletes, RuleTarget(F)) then
      Result:= Result + (if Result = '' then '' else ', ') + F;
end;

procedure TDLT4e4ReleasePackPayloadGuardTest.CheckRetiredRules(const pIss: TArray<string>);
begin
  var Shipped: TArray<string>:= nil;
  for var L: string in TFile.ReadAllLines(TDLPaths.Repo(RULES_250_REL)) do
    if (L.Trim <> '') and not L.StartsWith('#') then
      Shipped:= Shipped + [L.Trim];
  FRec.Add(ID_R_LIST, Length(Shipped) = RULES_250_COUNT, 'files=' + IntToStr(Length(Shipped)));
  var Deletes: TArray<string>:= InstallDeleteNames(pIss);
  var Missing: string:= RetiredWithoutDelete(Shipped, Deletes);
  FRec.Add(ID_R_RETIRED, Missing = '', 'no [InstallDelete] line for: ' + Missing);
  var Wrong: string:= '';
  for var D: string in Deletes do
    if not D.StartsWith(RuleTarget('')) or ContainsStr(D, '*') or ContainsStr(D, '?')
      or TFile.Exists(TDLPaths.Repo('rules\' + D.Substring(Length(RuleTarget(''))))) then
      Wrong:= Wrong + D + '; ';
  FRec.Add(ID_R_EXACT, Wrong = '', 'the user may keep rule files there: ' + Wrong);
  FRec.Add(ID_R_CONTROL, ContainsStr(RetiredWithoutDelete(Shipped, nil), 'type-alias-not-distinct.scm'), 'the check cannot fail');
end;

procedure TDLT4e4ReleasePackPayloadGuardTest.CheckConsole(const pText: string; const pIss: TArray<string>);
begin
  // check 6 -- v170 CONSOLE-S2D: dl-console.exe + console-commands.json travel together beside the engine (zip root, {app}\bin).
  var Bi: string:= TFile.ReadAllText(TDLPaths.Repo(BI_REL));
  var Stage: string:= TFile.ReadAllText(TDLPaths.Repo(STAGE_REL));
  var Norm: string:= TFile.ReadAllText(TDLPaths.Repo(NORM_REL));
  FRec.Add(ID_C_RELEASE, ContainsStr(pText, 'build_dl_console.bat') and C4Rx(pText, 'build_dl_console\.bat[^\r\n]*" Release'), 'no Release build of dl-console');
  FRec.Add(ID_C_STAGE, C4Rx(pText, 'stage-engine\.ps1[^\r\n]*dl-console\.exe[^\r\n]*dll-win64\\dl-console\.exe'), 'dll-win64\dl-console.exe is not staged');
  FRec.Add(ID_C_EXE, ContainsStr(pText, '"third_party\dll-win64\dl-console.exe") $stg'), 'not copied');
  FRec.Add(ID_C_JSON, ContainsStr(pText, '"features\generated\console-commands.json") $stg'), 'not copied');
  FRec.Add(ID_C_NEED_EXE, C4Rx(pText, 'foreach \(\$need in ''[^)]*''dl-console\.exe'''), 'the exe is not in the required list');
  FRec.Add(ID_C_NEED_JSON, C4Rx(pText, 'foreach \(\$data in ''console-commands\.json''[^)]*\)'), 'the data file is not in the required list');
  // format-method (2.12): YADF2 is MPL-2.0, so the program never travels without its licence and its source.
  FRec.Add(ID_F_ZIP, C4Rx(pText, 'foreach \(\$data in [^)]*''yadf2/YADF2\.exe''[^)]*''yadf2/YADF2-source\.zip''[^)]*''yadf2/LICENSE-YADF2-MPL-2\.0\.txt'''), 'not in the required list');
  FRec.Add(ID_F_SETUP, (IssHits(pIss, '^Source: "\{#RepoRoot\}\\third_party\\yadf2\\bin64\\\*";\s+DestDir: "\{app\}\\bin\\yadf2"') = 1)
    and (IssHits(pIss, '^Source: "\{#RepoRoot\}\\third_party\\yadf2\\LICENSE-\*\.txt"') = 1)
    and (IssHits(pIss, '^Source: "\{#RepoRoot\}\\third_party\\yadf2\\YADF2-source\.zip"') = 1), 'a line is missing in drag-lint.iss');
  FRec.Add(ID_C_NORM, ContainsStr(Norm, 'build_dl_console.bat') and ContainsStr(Norm, 'dll-win64\dl-console.exe') and ContainsStr(Norm, 'console-commands.json'), 'build_draglint_win64.bat does not stage them');
  for var S: TIssLine in CONSOLE_SETUP do
    FRec.Add(ConsoleSetupId(S.What), IssHits(pIss, S.Rx) = 1, 'no .iss line matches ' + S.Rx);
  FRec.Add(ID_C_ICONS, IssHits(pIss, '^\[Icons\]') = 1, 'no [Icons] section');
  FRec.Add(ID_C_BI_NEEDS, ContainsStr(Bi, '"$EngineDir\dl-console.exe"') and ContainsStr(Bi, '"$EngineDir\console-commands.json"'), 'a missing console file would not stop the setup');
  FRec.Add(ID_C_BI_IMPORTS, ContainsStr(Bi, '''dl-console.exe'''), 'its C runtime imports are not checked');
  FRec.Add(ID_C_STAGE_BOTH, ContainsStr(Stage, '''dl-console.exe''') and ContainsStr(Stage, '''console-commands.json'''), 'the staged engine folder would lack them');
  var Cut: TArray<string>:= nil;
  for var L: string in pIss do
    if not TRegEx.IsMatch(L, CONSOLE_SETUP[3].Rx, [roIgnoreCase]) then
      Cut:= Cut + [L];
  FRec.Add(ID_C_CONTROL, (IssHits(Cut, CONSOLE_SETUP[3].Rx) = 0) and (Length(Cut) = Length(pIss) - 1), 'the check cannot fail');
  var Names: TArray<string>:= StageNames(Stage);
  FRec.Add(ID_C_LIST, HasName(Names, 'dl-console.exe') and HasName(Names, 'console-commands.json') and (Length(Names) >= STAGE_MIN_FILES), 'names=' + IntToStr(Length(Names)));
end;

procedure TDLT4e4ReleasePackPayloadGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e4releasepackpayloadguard');
  try
    var Text: string:= TFile.ReadAllText(TDLPaths.Repo(PACK_REL));
    // check 1 -- every literal source the pack copies exists
    for var P: string in PackPaths do
    begin
      var Full: string:= TDLPaths.Repo(P);
      if P.StartsWith('WWW\', True) and not TDirectory.Exists(TDLPaths.Repo('WWW')) then
        FRec.Add(PathId(P), True, 'SKIP: the WWW repository is not in this checkout')
      else if ContainsStr(P, '*') or ContainsStr(P, '?') then
        FRec.Add(PathId(P), (TDirectory.Exists(ExtractFileDir(Full))) and (Length(TDirectory.GetFiles(ExtractFileDir(Full), ExtractFileName(Full))) > 0), 'wildcard matched nothing')
      else
        FRec.Add(PathId(P), TFile.Exists(Full) or TDirectory.Exists(Full), 'no such file in the repo');
    end;
    // check 2 -- the component converter is still in the payload
    for var N: TNeed in NEEDS do
      FRec.Add(N.What, ContainsStr(Text, N.Needle), 'build\pack-lint-release.ps1 no longer contains: ' + N.Needle);
    // The catalog index stores ABSOLUTE paths into the build machine's checkout, so shipping it is a DECISION.
    FRec.Add(ID_NOT_SHIPPED, not ContainsStr(Text, 'convrules-catalog.index")'), 'the catalog index carries absolute build-machine paths and must not be packed');
    // check 3 -- featuregen (a developer tool) is NOT in the payload
    FRec.Add(ID_NO_EXE, not C4Rx(Text, 'featuregen\.exe'), 'the pack script mentions featuregen.exe -- the tool must not be packed');
    FRec.Add(ID_NO_COPY, not C4Rx(Text, 'src\\tools\\featuregen'), 'the pack script reaches into src\tools\featuregen');
    FRec.Add(ID_GATE, ContainsStr(Text, 'featuregen-gate.ps1'), 'the pack script no longer gates on the generated pages');
    // check 4 -- the offline feature list ships beside the engine
    FRec.Add(ID_HELP_SRC, ContainsStr(Text, 'Join-Path $repo "WWW\help\dl\index.json"'), 'the help line would show "(feature list not installed)" in every release');
    FRec.Add(ID_HELP_DST, ContainsStr(Text, 'Join-Path $stg "help\dl\index.json"'), 'the plugin looks for <engine dir>\help\dl\index.json');
    // check 5 -- the setup carries what the zips carry beside the engine
    var Iss: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(ISS_REL));
    for var S: TIssLine in SETUP do
      FRec.Add(SetupId(S.What), IssHits(Iss, S.Rx) = 1, 'no [Files] line matches ' + S.Rx);
    for var V: string in VendorFiles do
      FRec.Add(VendorId(V), IssHits(Iss, '^Source: "\{#Books\}\\vendor\\' + TRegEx.Escape(V) + '"') = 1, 'the zips ship it, the setup does not');
    var Books: TArray<string>:= nil;
    for var L: string in Iss do
      if TRegEx.IsMatch(L, '^Source: "\{#(CastLib|Books)', [roIgnoreCase]) and not TRegEx.IsMatch(L, 'README\.md', [roIgnoreCase]) then
        Books:= Books + [L];
    var NoKeep: Integer:= 0;
    for var B: string in Books do
      if not TRegEx.IsMatch(B, 'BeforeInstall: KeepEditedBook\(', [roIgnoreCase]) then
        Inc(NoKeep);
    FRec.Add(ID_KEEP, (NoKeep = 0) and (Length(Books) = BOOK_COUNT), 'books=' + IntToStr(Length(Books)));
    var Released: Integer:= IssHits(Iss, '^\s+ReleaseBook\(');
    FRec.Add(ID_RELEASE, Released = Length(Books), 'ReleaseBook calls=' + IntToStr(Released));
    FRec.Add(ID_UNINSTALL, IssHits(Iss, 'CurUninstallStep = usUninstall then ReleaseBooks') = 1, 'not called');
    // positive control: the same check fails on a copy without the line
    var Cut: TArray<string>:= nil;
    for var L: string in Iss do
      if not TRegEx.IsMatch(L, SETUP[0].Rx, [roIgnoreCase]) then
        Cut:= Cut + [L];
    FRec.Add(ID_CONTROL, (IssHits(Cut, SETUP[0].Rx) = 0) and (Length(Cut) = Length(Iss) - 1), 'the check cannot fail');
    CheckConsole(Text, Iss);
    CheckProgramSet(Text, Iss);
    CheckRetiredRules(Iss);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e4ReleasePackPayloadGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e4ReleasePackPayloadGuardTest.T1ReleasePackPayloadGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order.</summary>
function Ids: TArray<string>;
begin
  Result:= [];
  for var P: string in PackPaths do
    Result:= Result + [PathId(P)];
  for var N: TNeed in NEEDS do
    Result:= Result + [N.What];
  Result:= Result + [ID_NOT_SHIPPED, ID_NO_EXE, ID_NO_COPY, ID_GATE, ID_HELP_SRC, ID_HELP_DST];
  for var S: TIssLine in SETUP do
    Result:= Result + [SetupId(S.What)];
  for var V: string in VendorFiles do
    Result:= Result + [VendorId(V)];
  Result:= Result + [ID_KEEP, ID_RELEASE, ID_UNINSTALL, ID_CONTROL,
    ID_C_RELEASE, ID_C_STAGE, ID_C_EXE, ID_C_JSON, ID_C_NEED_EXE, ID_C_NEED_JSON, ID_C_NORM];
  for var S: TIssLine in CONSOLE_SETUP do
    Result:= Result + [ConsoleSetupId(S.What)];
  Result:= Result + [ID_C_ICONS, ID_C_BI_NEEDS, ID_C_BI_IMPORTS, ID_C_STAGE_BOTH, ID_C_CONTROL, ID_C_LIST, ID_F_ZIP, ID_F_SETUP];
  for var P: string in PROGRAMS do
    Result:= Result + [ProgramId(P)];
  Result:= Result + [ID_P_BITS_ZIP, ID_P_BITS_LAYOUT, ID_P_BITS_SETUP, ID_P_CONTROL,
    ID_R_LIST, ID_R_RETIRED, ID_R_EXACT, ID_R_CONTROL];
end;

initialization
  TC4Registry.Add('T1ReleasePackPayloadGuardCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e4ReleasePackPayloadGuardTest);

end.