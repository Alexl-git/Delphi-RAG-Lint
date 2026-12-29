; drag-lint tool-set installer (job R2 / T9c).
;
; Design: docs\superpowers\specs\2026-10-05-R2-installer-design-note.md, with the
; owner's answers of 2026-10-05, 2026-10-06 and 2026-10-13. Build it with
; installer\Build-Installer.ps1, never with ISCC directly: the script reads the
; version from DRAGLINT_VERSION, checks the shipped engine reports that same
; version, checks every source exists, and passes the /D defines below.
;
; LAYOUT (owner D1: the runtime is FLAT -- the plugin BPL and the engine
; share one folder):
;   {app}\bin\                 drag-lint.exe + companions, tree-sitter DLLs, rules\,
;                              the Win32 plugin BPL, drag-lint.json
;   {app}\bin\vcruntime140.dll  the Microsoft C runtime the tree-sitter DLLs import, app-local
;   {app}\bin\casts.castlib, {app}\bin\convrules\   the cast library and rule books, beside the editor and the engine
;   {app}\bin\help\dl\index.json   the IDE help line's offline feature list (DragLint.Plugin.HelpIndex)
;   {app}\bin\yadf2\           the method formatter of format-method (YADF2, MPL-2.0) with its licences and source
;   {app}\bin\modules\         the data modules dl-data-firebird / dl-data-csv / dl-data-excel (Win64); modules\x86\dl-data-paradox
;                              (Win32: BDE is 32-bit). The engine finds them there (SPEC-PIPEMOD 5.6); no BDE and no
;                              Firebird client ship -- a module names what is missing at run time
;   {app}\bin\x64\             the Win64 plugin BPL (64-bit IDE only; a second file
;                              of the same name cannot share bin\)
;   {app}\bin\graphviz\bin\    dot.exe + its DLLs + config8 -- the engine finds its
;                              charts folder and dot.exe by layout, with no scripts
;   {app}\yadf\                YADF.exe, YADFSetup.exe, YADFOT.bpl (Win32); x64\ (Win64)
;   {app}\licenses\
;   {app}\report-pairs.example.json  (the engine reads {app}\report-pairs.json)
;
; REGISTRY. Everything is per user (HKCU) in both install modes (owner D4), and
; uninstall removes only what this installer wrote:
;   * Known Packages / Known Packages x64 -- one value each, named by OUR path.
;   * Software\drag-lint\DelphiPlugin\ExePath and Software\YADF\ExePath -- written
;     only when empty, dead, already ours, or the user agrees to replace it; removed
;     only when they still point at this install.
;   * draglint:// -- by drag-lint protocol register, undone by protocol unregister only
;     when this installer registered it (Software\drag-lint\Installer marker).
;
; WHY THE ENGINE PATH IS A SETTING, NOT A FILE BESIDE THE BPL. The plugin used to
; probe <bpl-dir>\drag-lint.exe; that step was removed on 2026-08-26 because a
; stale engine beside a BPL answered wrongly and silently. ExePath is the plugin's
; existing first resolution step, it serves the 32-bit and the 64-bit IDE alike,
; and the plugin finds drag-lint.json beside it.

#ifndef AppVersion
  #error AppVersion is not defined -- build with installer\Build-Installer.ps1
#endif
#ifndef EngineDir
  #error EngineDir is not defined -- build with installer\Build-Installer.ps1
#endif

#ifndef NumericVersion
  #error NumericVersion is not defined -- build with installer\Build-Installer.ps1
#endif

#ifndef ToolsDir
  #error ToolsDir is not defined -- build with installer\Build-Installer.ps1
#endif
#ifndef HelpIndex
  #error HelpIndex is not defined -- build with installer\Build-Installer.ps1
#endif
#ifndef VcRedistDir
  #error VcRedistDir is not defined -- build with installer\Build-Installer.ps1
#endif
#ifndef Vsix
  #error Vsix is not defined -- build with installer\Build-Installer.ps1
#endif
#ifndef WebView2Setup
  #error WebView2Setup is not defined -- build with installer\Build-Installer.ps1
#endif

; INSTALLED LAYOUT V2, phase 4 (docs\superpowers\specs\2026-11-06-installed-layout-v2.md).
; ON by default since 2.1 (phase 5: the engine default is v2 too, DRAGLINT_LAYOUT=v1 is the way back):
; the starter manifest goes to {userappdata}\drag-lint (outDir %LOCALAPPDATA%\drag-lint\library) and an
; upgrade from a flat v1 install runs `manifest migrate --apply`. Build-Installer.ps1 -LayoutV1 defines
; LayoutV1 and builds the old flat setup (starter manifest beside the engine). Owner VM test:
; C:\TEMP\DL-2.1-VM-LAYOUT.html (installer\VM-TEST-CHECKLIST.md section L).
#ifndef LayoutV1
  #define LayoutV2
#endif

#define AppName "drag-lint"
#define IdeVer  "37.0"
#define IdeKey  "Software\Embarcadero\BDS\" + IdeVer
#define PlugKey "Software\drag-lint\DelphiPlugin"
#define InstKey "Software\drag-lint\Installer"
#define YadfKey "Software\YADF"
; the name of the engine hold setup and uninstall place (ide-release --owner): ending it never ends another owner's
#define HoldOwner "drag-lint-setup"

[Setup]
AppId={{6E0A3C52-3D7B-4C1E-9B0D-7F2A4D8E5C11}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppComments=Code intelligence for Delphi: explains, checks, documents and refactors your projects.
VersionInfoVersion={#NumericVersion}
VersionInfoProductVersion={#NumericVersion}
VersionInfoTextVersion={#AppVersion}
VersionInfoProductTextVersion={#AppVersion}
AppPublisher=Alexander Liberov
AppPublisherURL=https://github.com/
DefaultDirName={autopf}\drag-lint
DefaultGroupName=drag-lint
DisableProgramGroupPage=yes
; owner D4: "Just for me" (default, no admin) or "All users" (admin; Windows asks)
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir={#OutDir}
OutputBaseFilename=drag-lint-setup-{#AppVersion}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
LicenseFile={#RepoRoot}\installer\licenses\drag-lint-LICENSE.txt
UninstallDisplayName={#AppName} {#AppVersion}
CloseApplications=yes
RestartApplications=no
; (e) code signing: leave disabled until a certificate exists
; SignTool=drag-lint $f

[Types]
Name: "full";   Description: "Full installation"
Name: "norad";  Description: "No RAD Studio 13 (Delphi 5 to 12, VS Code, AI tools)"
Name: "custom"; Description: "Custom installation"; Flags: iscustom

[Components]
Name: "core";      Description: "drag-lint engine, rules and tools"; Types: full norad custom; Flags: fixed
Name: "convrules"; Description: "ConvRulesEditor (conversion rules editor)"; Types: full norad
Name: "console";   Description: "DL Console (a window for every drag-lint command; Start menu entry)"; Types: full norad
Name: "graph";     Description: "drag-lint-graph (call-graph tool)";          Types: full norad
Name: "graphviz";  Description: "Graphviz dot (needed by the charts)";        Types: full norad
Name: "plugin32";  Description: "IDE plugin for RAD Studio 13 (32-bit IDE)";  Types: full
Name: "plugin64";  Description: "IDE plugin for RAD Studio 13 (64-bit IDE)";  Types: full
Name: "yadf";      Description: "YADF formatter (YADF.exe + YADFSetup.exe)";  Types: full norad
Name: "yadfot32";  Description: "YADF IDE plugin (32-bit IDE)";               Types: full
Name: "yadfot64";  Description: "YADF IDE plugin (64-bit IDE)";               Types: full

Name: "vscode";    Description: "VS Code extension (installed when VS Code is found, else left as a .vsix file)"; Types: full norad
Name: "webview2";  Description: "Microsoft Edge WebView2 Runtime for the chart window (only if missing; downloads from Microsoft)"; Types: full norad

[Tasks]
Name: "protocol"; Description: "Register draglint:// links (click a chart node to open the source in the IDE)"; Components: core
Name: "mcp";      Description: "Register drag-lint as an MCP server for Claude Code, VS Code and Cursor"; Components: core; Flags: unchecked

[InstallDelete]
; Rule files an older setup installed and this version no longer ships (the rule is compiled in since 2.6). The engine
; loads every file in bin\rules, so an old copy would bring the old rule back. One line per file, never a wildcard: the
; folder may hold the user's own rules. DLT.T4e4.ReleasePackPayloadGuard names a missing line.
Type: files; Name: "{app}\bin\rules\type-alias-not-distinct.json"
Type: files; Name: "{app}\bin\rules\type-alias-not-distinct.scm"
; compiled in since 1.56; the setups of 1.38 to 1.55 installed these two
Type: files; Name: "{app}\bin\rules\fresh-instance-as-argument.json"
Type: files; Name: "{app}\bin\rules\fresh-instance-as-argument.scm"
; compiled in since 2.9
Type: files; Name: "{app}\bin\rules\gettickcount-wraparound.json"
Type: files; Name: "{app}\bin\rules\gettickcount-wraparound.scm"

[Files]
; ---- core: the engine and what it loads at start-up -------------------------
Source: "{#EngineDir}\drag-lint.exe";            DestDir: "{app}\bin"; Components: core; Flags: ignoreversion
Source: "{#EngineDir}\drag-lint-config.exe";     DestDir: "{app}\bin"; Components: core; Flags: ignoreversion
Source: "{#EngineDir}\dl-project-setup.exe";    DestDir: "{app}\bin"; Components: core; Flags: ignoreversion
Source: "{#EngineDir}\drag-lint-switch.exe";     DestDir: "{app}\bin"; Components: core; Flags: ignoreversion
Source: "{#EngineDir}\sqlite3.dll";             DestDir: "{app}\bin"; Components: core; Flags: ignoreversion
Source: "{#EngineDir}\tree-sitter.dll";          DestDir: "{app}\bin"; Components: core; Flags: ignoreversion
Source: "{#EngineDir}\tree-sitter-delphi13.dll"; DestDir: "{app}\bin"; Components: core; Flags: ignoreversion
Source: "{#EngineDir}\tree-sitter-dfm.dll";      DestDir: "{app}\bin"; Components: core; Flags: ignoreversion
; the parser DLLs import VCRUNTIME140.dll, which Windows does not have: app-local, Microsoft signed
Source: "{#VcRedistDir}\vcruntime140.dll";       DestDir: "{app}\bin"; Components: core; Flags: ignoreversion
; format-method: the method formatter, a program of its own (MPL-2.0) in a folder of its own: its parser DLLs are not the engine's
Source: "{#RepoRoot}\third_party\yadf2\bin64\*";          DestDir: "{app}\bin\yadf2"; Components: core; Flags: ignoreversion
Source: "{#RepoRoot}\third_party\yadf2\LICENSE-*.txt";    DestDir: "{app}\bin\yadf2"; Components: core; Flags: ignoreversion
Source: "{#RepoRoot}\third_party\yadf2\YADF2-source.zip"; DestDir: "{app}\bin\yadf2"; Components: core; Flags: ignoreversion
Source: "{#VcRedistDir}\vcruntime140.dll";                DestDir: "{app}\bin\yadf2"; Components: core; Flags: ignoreversion
Source: "{#HelpIndex}"; DestDir: "{app}\bin\help\dl"; DestName: "index.json"; Components: core; Flags: ignoreversion
Source: "{#EngineDir}\rules\*";                  DestDir: "{app}\bin\rules"; Components: core; Flags: ignoreversion recursesubdirs createallsubdirs
; v167 PIPEMOD: the data modules as staged (Build-Installer.ps1 checks the layout and bitness first). The test-only
; dl-data-fake is never staged; Excludes is the second fence. Under {app}\bin, so uninstall removes them with it.
Source: "{#EngineDir}\modules\*";                DestDir: "{app}\bin\modules"; Components: core; Excludes: "dl-data-fake*"; Flags: ignoreversion recursesubdirs
; starter manifest (R2-X2): zero sections is the engine's first-run state. Never
; overwritten, never removed -- after the first run it is the user's file. In an
; all-users install it sits under Program Files, so users get modify rights on it
; (drag-lint-config.exe edits it in place).
#ifdef LayoutV2
; v2: the starter goes to the installing user's roaming folder -- but only when no v1 manifest
; is beside the engine: an upgrade migrates that one instead ([Run]), and a roaming file
; placed first would make `manifest migrate` refuse (it never overwrites).
Source: "{#RepoRoot}\installer\drag-lint.starter-v2.json"; DestDir: "{userappdata}\drag-lint"; DestName: "drag-lint.json"; Components: core; Flags: onlyifdoesntexist uninsneveruninstall; Check: not HasV1Manifest
#else
Source: "{#RepoRoot}\installer\drag-lint.starter.json"; DestDir: "{app}\bin"; DestName: "drag-lint.json"; Components: core; Flags: onlyifdoesntexist uninsneveruninstall; Check: not IsAdminInstallMode
Source: "{#RepoRoot}\installer\drag-lint.starter.json"; DestDir: "{app}\bin"; DestName: "drag-lint.json"; Components: core; Flags: onlyifdoesntexist uninsneveruninstall; Permissions: users-modify; Check: IsAdminInstallMode
#endif
Source: "{#RepoRoot}\charts\report-pairs.example.json"; DestDir: "{app}"; Components: core; Flags: ignoreversion
Source: "{#RepoRoot}\docs\wiki\Wiki-Blocks-Authoring.md"; DestDir: "{app}\docs"; Components: core; Flags: ignoreversion
; ---- cast library + starter rule books (core: the convert-* verbs use them without the editor).
; They are text a user may edit in place. An upgrade keeps an edited or older copy as <file>.bak
; (KeepEditedBook); uninstall renames an edited copy to <file>.user.bak instead of deleting it (ReleaseBooks).
#define Books  RepoRoot + "\convrules"
#define CastLib RepoRoot + "\docs\examples\convrules\casts.castlib"
Source: "{#CastLib}";                                DestDir: "{app}\bin";                  Components: core; BeforeInstall: KeepEditedBook('{#GetSHA256OfFile(CastLib)}'); Flags: ignoreversion
Source: "{#Books}\sample.rules";                     DestDir: "{app}\bin\convrules";        Components: core; BeforeInstall: KeepEditedBook('{#GetSHA256OfFile(Books + "\sample.rules")}'); Flags: ignoreversion
Source: "{#Books}\BDE-to-FireDAC.rules";             DestDir: "{app}\bin\convrules";        Components: core; BeforeInstall: KeepEditedBook('{#GetSHA256OfFile(Books + "\BDE-to-FireDAC.rules")}'); Flags: ignoreversion
Source: "{#Books}\vendor\FireDAC_Migrate_BDE.rules"; DestDir: "{app}\bin\convrules\vendor"; Components: core; BeforeInstall: KeepEditedBook('{#GetSHA256OfFile(Books + "\vendor\FireDAC_Migrate_BDE.rules")}'); Flags: ignoreversion
Source: "{#Books}\vendor\FireDAC_Rename_Units.rules"; DestDir: "{app}\bin\convrules\vendor"; Components: core; BeforeInstall: KeepEditedBook('{#GetSHA256OfFile(Books + "\vendor\FireDAC_Rename_Units.rules")}'); Flags: ignoreversion
Source: "{#Books}\vendor\README.md";                 DestDir: "{app}\bin\convrules\vendor"; Components: core; Flags: ignoreversion
; ---- optional tools ---------------------------------------------------------
Source: "{#EngineDir}\drag-lint-open.exe"; DestDir: "{app}\bin"; Components: core; Flags: ignoreversion
; v160 VIEWHOST: the chart viewer host the IDE plugin docks into its chart frame, and its WebView2 loader (beside it)
Source: "{#EngineDir}\drag-lint-view.exe"; DestDir: "{app}\bin"; Components: core; Flags: ignoreversion
Source: "{#EngineDir}\WebView2Loader.dll"; DestDir: "{app}\bin"; Components: core; Flags: ignoreversion
Source: "{#EngineDir}\ConvRulesEditor.exe";  DestDir: "{app}\bin"; Components: convrules; Flags: ignoreversion
; v170 CONSOLE-S2D: the DL Console and the command data it reads beside the engine (Start menu entry in [Icons])
Source: "{#EngineDir}\dl-console.exe";           DestDir: "{app}\bin"; Components: console; Flags: ignoreversion
Source: "{#EngineDir}\console-commands.json";    DestDir: "{app}\bin"; Components: console; Flags: ignoreversion
Source: "{#ToolsDir}\dl-field-repo.exe";     DestDir: "{app}\bin"; Components: core; Flags: ignoreversion
Source: "{#ToolsDir}\dl-field-repo-std.exe"; DestDir: "{app}\bin"; Components: core; Flags: ignoreversion
Source: "{#EngineDir}\drag_lint_graph.exe";  DestDir: "{app}\bin"; Components: graph; Flags: ignoreversion
Source: "{#GraphvizBin}\dot.exe";  DestDir: "{app}\bin\graphviz\bin"; Components: graphviz; Flags: ignoreversion
Source: "{#GraphvizBin}\*.dll";    DestDir: "{app}\bin\graphviz\bin"; Components: graphviz; Flags: ignoreversion
Source: "{#GraphvizBin}\config8";  DestDir: "{app}\bin\graphviz\bin"; Components: graphviz; Flags: ignoreversion
; ---- IDE plugins (a BPL loads only in the IDE it was built for: 37.0) --------
Source: "{#Plugin32Dir}\dclDragLintWizard.bpl"; DestDir: "{app}\bin";     Components: plugin32; Check: InstallPlugin32; Flags: ignoreversion
Source: "{#EngineDir}\dclDragLintWizard.bpl";   DestDir: "{app}\bin\x64"; Components: plugin64; Check: InstallPlugin64; Flags: ignoreversion
; ---- YADF (owner 2026-10-13: a component; YADFSetup is its settings editor) ---
Source: "{#YadfDir}\Win64\Release\EXE\YADF.exe";      DestDir: "{app}\yadf";     Components: yadf; Flags: ignoreversion
Source: "{#YadfDir}\Win64\Release\EXE\YADFSetup.exe"; DestDir: "{app}\yadf";     Components: yadf; Flags: ignoreversion
Source: "{#YadfDir}\Win32\Release\EXE\YADFOT.bpl";    DestDir: "{app}\yadf";     Components: yadfot32; Check: InstallYadfot32; Flags: ignoreversion
Source: "{#YadfDir}\Win64\Release\EXE\YADFOT.bpl";    DestDir: "{app}\yadf\x64"; Components: yadfot64; Check: InstallYadfot64; Flags: ignoreversion
; YADF's Options-page preview sample. YADF before 1.0.19.0 looks for Demo\Sample.pas beside
; the HOST module (yadf\ serves YADFSetup.exe and the 32-bit YADFOT; the 64-bit YADFOT needs its
; own copy). Newer YADF (4b01ac1) embeds the sample and writes it once per user to
; %APPDATA%\YADF itself, so it is shipped ONLY with the old binaries -- decided at compile time
; from the packaged YADF.exe. Missing is harmless either way (a built-in snippet is shown).
; Gate: version < 1.0.19.0 (the first release that embeds it). An unreadable version SHIPS the
; copies: extra files are ignored by a new build, while a missing sample costs an old one its preview.
#define YadfPacked 0
#define YadfVerStr GetPackedVersion(YadfDir + "\Win64\Release\EXE\YADF.exe", YadfPacked)
#pragma message "YADF.exe version: " + (YadfVerStr == "" ? "unreadable" : YadfVerStr)
#if YadfVerStr == "" || YadfPacked < PackVersionComponents(1, 0, 19, 0)
Source: "{#YadfDir}\Demo\Sample.pas"; DestDir: "{app}\yadf\Demo";     Components: yadf or yadfot32; Flags: ignoreversion
Source: "{#YadfDir}\Demo\Sample.pas"; DestDir: "{app}\yadf\x64\Demo"; Components: yadfot64; Check: InstallYadfot64; Flags: ignoreversion
#endif
; ---- licences ---------------------------------------------------------------
Source: "{#RepoRoot}\installer\licenses\*.txt"; DestDir: "{app}\licenses"; Components: core; Flags: ignoreversion
Source: "{#YadfDir}\LICENSE"; DestDir: "{app}\licenses"; DestName: "YADF-LICENSE.txt"; Components: yadf; Flags: ignoreversion
Source: "{#Vsix}"; DestDir: "{app}\vscode"; DestName: "drag-lint.vsix"; Components: vscode; Flags: ignoreversion
; Microsoft's Evergreen Bootstrapper (signature checked by Build-Installer.ps1). Run only when no runtime is
; there and the component is ticked: it downloads the runtime from Microsoft.
Source: "{#WebView2Setup}"; DestDir: "{tmp}"; Components: webview2; Check: not HaveWebView2; Flags: deleteafterinstall

[Icons]
; Start menu: Start > drag-lint > DL Console (DefaultGroupName; the group is removed with the last entry on uninstall)
Name: "{group}\DL Console"; Filename: "{app}\bin\dl-console.exe"; WorkingDir: "{userdocs}"; Comment: "A window for every drag-lint command"; Components: console

[Registry]
; plugin registration: ONE value each, named by our own path; uninstall deletes
; exactly that value and never touches other Known Packages entries.
Root: HKCU; Subkey: "{#IdeKey}\Known Packages";     ValueType: string; ValueName: "{app}\bin\dclDragLintWizard.bpl";     ValueData: "drag-lint IDE plugin"; Components: plugin32; Check: InstallPlugin32; Flags: uninsdeletevalue
Root: HKCU; Subkey: "{#IdeKey}\Known Packages x64"; ValueType: string; ValueName: "{app}\bin\x64\dclDragLintWizard.bpl"; ValueData: "drag-lint IDE plugin"; Components: plugin64; Check: InstallPlugin64; Flags: uninsdeletevalue
Root: HKCU; Subkey: "{#IdeKey}\Known Packages";     ValueType: string; ValueName: "{app}\yadf\YADFOT.bpl";     ValueData: "YADF formatter"; Components: yadfot32; Check: InstallYadfot32; Flags: uninsdeletevalue
Root: HKCU; Subkey: "{#IdeKey}\Known Packages x64"; ValueType: string; ValueName: "{app}\yadf\x64\YADFOT.bpl"; ValueData: "YADF formatter"; Components: yadfot64; Check: InstallYadfot64; Flags: uninsdeletevalue
; marker: this installer registered draglint:// (read by the uninstaller)
Root: HKCU; Subkey: "{#InstKey}"; ValueType: string; ValueName: "ProtocolRegisteredBy"; ValueData: "{app}"; Tasks: protocol; Check: RegisterProtocol; Flags: uninsdeletevalue uninsdeletekeyifempty

[Run]
#ifdef LayoutV2
; v2 upgrade from a flat v1 install: one-time, explicit migration (owner ruling 2). v2 is the engine
; default since 2.1, so no variable is forced: a user who set DRAGLINT_LAYOUT=v1 gets a refusal (exit 2)
; and keeps the flat layout. As the original user, so %APPDATA% is theirs. It renames the old file,
; never deletes it.
Filename: "{app}\bin\drag-lint.exe"; Parameters: "manifest migrate --apply"; StatusMsg: "Moving drag-lint.json to the user profile ..."; Components: core; Check: HasV1Manifest; Flags: runhidden runasoriginaluser waituntilterminated
#endif
Filename: "{app}\bin\drag-lint.exe"; Parameters: "protocol register --handler ""{app}\bin\drag-lint-open.exe"" --force"; StatusMsg: "Registering draglint:// ..."; Tasks: protocol; Check: RegisterProtocol; Flags: runhidden runasoriginaluser waituntilterminated
Filename: "{app}\bin\drag-lint.exe"; Parameters: "mcp-config --all --engine ""{app}\bin\drag-lint.exe"""; StatusMsg: "Registering the MCP server ..."; Tasks: mcp; Flags: runhidden runasoriginaluser waituntilterminated
Filename: "{app}\yadf\YADFSetup.exe"; Description: "Open YADFSetup to choose formatting settings"; Components: yadf; Flags: postinstall nowait skipifsilent unchecked runasoriginaluser

Filename: "{tmp}\MicrosoftEdgeWebview2Setup.exe"; Parameters: "/silent /install"; StatusMsg: "Installing the Microsoft Edge WebView2 Runtime (download from Microsoft) ..."; Components: webview2; Check: not HaveWebView2; Flags: waituntilterminated

[UninstallRun]
Filename: "{app}\bin\drag-lint.exe"; Parameters: "protocol unregister"; RunOnceId: "UnregisterProtocol"; Check: WeRegisteredProtocol; Flags: runhidden waituntilterminated
Filename: "{app}\bin\drag-lint.exe"; Parameters: "mcp-config --all --remove"; RunOnceId: "RemoveMcp"; Tasks: mcp; Flags: runhidden waituntilterminated

[Code]
{ ---- IDE detection (owner D2: offer the plugin only where RAD Studio 13 is) - }

#ifdef LayoutV2
{ True while a flat v1 manifest sits beside the engine (an upgrade not migrated yet). }
function HasV1Manifest: Boolean;
begin
  Result:= FileExists(ExpandConstant('{app}\bin\drag-lint.json'));
end;
#endif

function IdeRoot: string;
begin
  Result:= '';
  if not RegQueryStringValue(HKCU, '{#IdeKey}', 'RootDir', Result) then
    if not RegQueryStringValue(HKLM32, 'SOFTWARE\Embarcadero\BDS\{#IdeVer}', 'RootDir', Result) then
      Result:= '';
end;

function Have32BitIde: Boolean;
begin
  Result:= (IdeRoot <> '') and FileExists(AddBackslash(IdeRoot) + 'bin\bds.exe');
end;

function Have64BitIde: Boolean;
begin
  Result:= (IdeRoot <> '') and FileExists(AddBackslash(IdeRoot) + 'bin64\bds.exe');
end;

function IdeRunning: Boolean;
var
  Wmi, Svc, Procs: Variant;
begin
  Result:= False;
  try
    Wmi:= CreateOleObject('WbemScripting.SWbemLocator');
    Svc:= Wmi.ConnectServer('.', 'root\CIMV2');
    Procs:= Svc.ExecQuery('SELECT ProcessId FROM Win32_Process WHERE Name = ''bds.exe''');
    Result:= Procs.Count > 0;
  except
    Result:= False;  { cannot tell -- the file copy itself fails loudly on a locked BPL }
  end;
end;

{ Another copy of the same package already registered (e.g. a developer's
  repo build) makes the IDE refuse to load one of them. Returns that path. }
function OtherRegistration(const Subkey, BplName, Ours: string): string;
var
  Names: TArrayOfString;
  I    : Integer;
begin
  Result:= '';
  if RegGetValueNames(HKCU, Subkey, Names) then
    for I:= 0 to GetArrayLength(Names) - 1 do
      if (CompareText(ExtractFileName(Names[I]), BplName) = 0) and (CompareText(Names[I], Ours) <> 0) then
      begin
        Result:= Names[I];
        Exit;
      end;
end;

{ One plugin slot: Subkey (Known Packages or Known Packages x64), the BPL file
  name, and the path this install registers. }
function SlotOther(Slot: Integer): string;
begin
  case Slot of
    0: Result:= OtherRegistration('{#IdeKey}\Known Packages',     'dclDragLintWizard.bpl', ExpandConstant('{app}\bin\dclDragLintWizard.bpl'));
    1: Result:= OtherRegistration('{#IdeKey}\Known Packages x64', 'dclDragLintWizard.bpl', ExpandConstant('{app}\bin\x64\dclDragLintWizard.bpl'));
    2: Result:= OtherRegistration('{#IdeKey}\Known Packages',     'YADFOT.bpl', ExpandConstant('{app}\yadf\YADFOT.bpl'));
  else Result:= OtherRegistration('{#IdeKey}\Known Packages x64', 'YADFOT.bpl', ExpandConstant('{app}\yadf\x64\YADFOT.bpl'));
  end;
end;

{ Whether to install the plugin in Slot. Needs its IDE. A SILENT install never
  adds a second registration of a package already registered from elsewhere --
  the IDE would refuse one of them, and nobody is there to be warned -- so it
  skips that plugin and logs why. An interactive install has already asked on
  the components page (NextButtonClick), so the user's choice stands. }
function InstallSlot(Slot: Integer): Boolean;
var
  Other: string;
begin
  if (Slot = 0) or (Slot = 2) then Result:= Have32BitIde else Result:= Have64BitIde;
  if not Result or not WizardSilent then Exit;
  Other:= SlotOther(Slot);
  if Other <> '' then
  begin
    Result:= False;
    Log('plugin slot ' + IntToStr(Slot) + ' skipped: the same package is already registered from ' + Other);
  end;
end;

function InstallPlugin32: Boolean; begin Result:= InstallSlot(0); end;
function InstallPlugin64: Boolean; begin Result:= InstallSlot(1); end;
function InstallYadfot32: Boolean; begin Result:= InstallSlot(2); end;
function InstallYadfot64: Boolean; begin Result:= InstallSlot(3); end;
{ ---- draglint:// (owner D5: ask before replacing an existing registration) - }

var
  ProtocolDecided, ProtocolOk: Boolean;

{ True when the protocol task should run: either nothing is
  registered yet or the user agreed to replace it. A silent install never
  replaces an existing registration. Asked once. }
function RegisterProtocol: Boolean;
var
  Cmd: string;
begin
  if not ProtocolDecided then
  begin
    ProtocolDecided:= True;
    ProtocolOk:= True;
    if RegQueryStringValue(HKCU, 'Software\Classes\draglint\shell\open\command', '', Cmd) then
      if WizardSilent then
        ProtocolOk:= False
      else
        ProtocolOk:= MsgBox('draglint:// links are already registered:' + #13#10 + Cmd + #13#10#13#10 +
          'Register them for this installation instead?', mbConfirmation, MB_YESNO) = IDYES;
    if not ProtocolOk then Log('draglint://: not registered by this setup');
  end;
  Result:= ProtocolOk;
end;
{ ---- the components page: grey out what this machine cannot use --------- }

function ComponentIndex(const Prefix: string): Integer;
var
  I: Integer;
begin
  Result:= -1;
  for I:= 0 to WizardForm.ComponentsList.Items.Count - 1 do
    if Pos(Prefix, WizardForm.ComponentsList.ItemCaption[I]) = 1 then
    begin
      Result:= I;
      Exit;
    end;
end;

procedure DisableComponent(const Prefix, Why: string);
var
  I: Integer;
begin
  I:= ComponentIndex(Prefix);
  if I < 0 then Exit;
  WizardForm.ComponentsList.Checked[I]:= False;
  WizardForm.ComponentsList.ItemEnabled[I]:= False;
  WizardForm.ComponentsList.ItemCaption[I]:= WizardForm.ComponentsList.ItemCaption[I] + ' -- ' + Why;
end;

{ ---- optional foreign parts ---------------------------------------------- }

const
  WebView2Client = 'Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}';

function WebView2Version(Root: Integer; const Key: string): Boolean;
var
  Pv: string;
begin
  Result:= RegQueryStringValue(Root, Key, 'pv', Pv) and (Pv <> '') and (Pv <> '0.0.0.0');
end;

{ The two places Microsoft names for the Evergreen runtime (per machine, per user). }
function HaveWebView2: Boolean;
begin
  Result:= WebView2Version(HKLM32, 'SOFTWARE\' + WebView2Client) or WebView2Version(HKCU, 'Software\' + WebView2Client);
end;

{ code.cmd of a user or a machine install of VS Code, '' when neither is there. }
function VsCodeCmd: string;
begin
  Result:= ExpandConstant('{localappdata}\Programs\Microsoft VS Code\bin\code.cmd');
  if FileExists(Result) then Exit;
  Result:= ExpandConstant('{commonpf64}\Microsoft VS Code\bin\code.cmd');
  if not FileExists(Result) then Result:= '';
end;

{ Parts drag-lint can use but the setup may not or does not install: named with the official page when missing. }
function MissingParts(const NewLine: string): string;
var
  Dir: string;
begin
  Result:= '';
  if not (FileExists(ExpandConstant('{sys}\fbclient.dll')) or RegKeyExists(HKLM64, 'SOFTWARE\Firebird Project\Firebird Server\Instances')) then
    Result:= Result + '  Firebird client (only to read a live Firebird database): https://firebirdsql.org/en/server-packages/' + NewLine;
  if not RegQueryStringValue(HKLM32, 'SOFTWARE\Borland\Database Engine', 'DLLPATH', Dir) then
    Result:= Result + '  Borland Database Engine (only to read Paradox tables): from Embarcadero, with your RAD Studio licence' + NewLine;
  if not RegKeyExists(HKLM64, 'SOFTWARE\GitForWindows') then
    Result:= Result + '  Git (only for change history of a Git project): https://git-scm.com/download/win' + NewLine;
  if Result <> '' then
    Result:= 'Optional parts not found on this computer (not installed by this setup):' + NewLine + Result;
end;

function UpdateReadyMemo(Space, NewLine, MemoUserInfoInfo, MemoDirInfo, MemoTypeInfo, MemoComponentsInfo,
  MemoGroupInfo, MemoTasksInfo: String): String;
begin
  Result:= MemoDirInfo + NewLine + NewLine + MemoTypeInfo + NewLine + NewLine + MemoComponentsInfo;
  if MemoTasksInfo <> '' then Result:= Result + NewLine + NewLine + MemoTasksInfo;
  Result:= Result + NewLine + NewLine + MissingParts(NewLine);
end;

{ First install on a machine without RAD Studio 13: preselect the matching type. A choice made before, or on
  the command line, is never overridden. The index is the order of [Types]. }
procedure InitializeWizard;
begin
  if Have32BitIde or Have64BitIde then Exit;
  if (ExpandConstant('{param:TYPE}') <> '') or (ExpandConstant('{param:COMPONENTS}') <> '') then Exit;
  if RegKeyExists(HKA, 'Software\Microsoft\Windows\CurrentVersion\Uninstall\' + ExpandConstant('{#emit SetupSetting("AppId")}') + '_is1') then Exit;
  WizardForm.TypesCombo.ItemIndex:= 1;
  WizardForm.TypesCombo.OnChange(WizardForm.TypesCombo);
end;

procedure InstallVsCodeExtension;
var
  Code, Vsix: string;
  R: Integer;
begin
  Vsix:= ExpandConstant('{app}\vscode\drag-lint.vsix');
  Code:= VsCodeCmd;
  R:= -1;
  if (Code <> '') and ExecAsOriginalUser(ExpandConstant('{cmd}'), '/c ""' + Code + '" --install-extension "' + Vsix + '""',
    '', SW_HIDE, ewWaitUntilTerminated, R) and (R = 0) then
  begin
    RegWriteStringValue(HKCU, '{#InstKey}', 'VsCodeExtension', ExpandConstant('{app}'));
    Exit;
  end;
  SuppressibleMsgBox('The VS Code extension was not installed (VS Code not found, or it reported an error).' + #13#10 +
    'It is at ' + Vsix + #13#10 + 'In VS Code run "Extensions: Install from VSIX..." and pick that file.' + #13#10 +
    'VS Code: https://code.visualstudio.com/download', mbInformation, MB_OK, IDOK);
end;

{ The VS Code extension reads this when its configured engine is not there. }
procedure WriteInstalledEngine;
begin
  ForceDirectories(ExpandConstant('{localappdata}\drag-lint'));
  SaveStringsToUTF8File(ExpandConstant('{localappdata}\drag-lint\installed-engine'), [ExpandConstant('{app}\bin\drag-lint.exe')], False);
end;

procedure CurPageChanged(CurPageID: Integer);
begin
  if CurPageID = wpSelectComponents then
  begin
    if HaveWebView2 then
      DisableComponent('Microsoft Edge WebView2', 'already installed');
    if not Have32BitIde then
    begin
      DisableComponent('IDE plugin for RAD Studio 13 (32-bit', 'RAD Studio 13 not found');
      DisableComponent('YADF IDE plugin (32-bit', 'RAD Studio 13 not found');
    end;
    if not Have64BitIde then
    begin
      DisableComponent('IDE plugin for RAD Studio 13 (64-bit', '64-bit IDE not found');
      DisableComponent('YADF IDE plugin (64-bit', '64-bit IDE not found');
    end;
  end;
end;

{ Interactive only: silent installs skip the wizard pages. InstallSlot enforces
  the same two rules (IDE present, no second registration) in silent mode. }
function NextButtonClick(CurPageID: Integer): Boolean;
var
  Slot : Integer;
  Comp : array[0..3] of string;
  What : array[0..3] of string;
  Other: string;
begin
  Result:= True;
  if CurPageID <> wpSelectComponents then Exit;
  Comp[0]:= 'plugin32'; What[0]:= 'The drag-lint IDE plugin (32-bit IDE)';
  Comp[1]:= 'plugin64'; What[1]:= 'The drag-lint IDE plugin (64-bit IDE)';
  Comp[2]:= 'yadfot32'; What[2]:= 'The YADF IDE plugin (32-bit IDE)';
  Comp[3]:= 'yadfot64'; What[3]:= 'The YADF IDE plugin (64-bit IDE)';
  for Slot:= 0 to 3 do
  begin
    if not WizardIsComponentSelected(Comp[Slot]) then Continue;
    Other:= SlotOther(Slot);
    if Other = '' then Continue;
    Result:= MsgBox(What[Slot] + ' is already registered from' + #13#10 + Other + #13#10#13#10 +
      'Two copies of the same package make the IDE refuse to load one of them. Remove that entry ' +
      '(Component > Install Packages) or untick it here.' + #13#10#13#10 + 'Continue anyway?',
      mbConfirmation, MB_YESNO) = IDYES;
    if not Result then Exit;
  end;
end;
{ DEC-13 (owner 2026-10-28): replacing an engine is a CHANNEL stop first, never a kill.
  The previous install's engine is asked to hold off its respawn (ide-release). Then the
  engines that run FROM the install's bin folder (lsp, cycles --fix, index, lint-all) -- only they lock the
  files this setup replaces -- are asked to stand down cleanly (2.6: stop-now --exe-dir); an
  engine copy elsewhere is not contacted. An index run stops between files with its database
  consistent; the same command resumes. The NEW engine asks, from the temporary folder: an
  installed engine older than 2.6 knows no --exe-dir, and the request on the channel is the
  one it already answers. It needs only the files extracted below. Whatever does not comply
  is left to CloseApplications (Restart Manager), the last resort. A missing old engine, or
  one older than the channel, is simply a no-op. NEVER an unscoped stop here.
  The hold is the setup's own (--owner): DeinitializeSetup ends it, also after a cancel or a failure. }
var
  HoldPlaced: Boolean;

{ Ends the hold setup or uninstall placed; other owners' holds stay. A process that dies without
  coming here leaves a hold that lapses by itself (900 s). }
procedure ReleaseHold;
var
  Engine: String;
  Rc: Integer;
begin
  if not HoldPlaced then Exit;
  Engine:= ExpandConstant('{tmp}\drag-lint.exe');
  if Exec(Engine, 'ide-release --resume --owner {#HoldOwner}', '', SW_HIDE, ewWaitUntilTerminated, Rc) then
  begin
    HoldPlaced:= False;
    Log('engine hold ended, exit code ' + IntToStr(Rc));
  end
  else
    Log('the engine hold could not be ended, it lapses by itself: ' + SysErrorMessage(Rc));
end;

procedure StopRunningEngines;
var
  Old: String;
  Rc: Integer;
begin
  Old:= ExpandConstant('{app}\bin\drag-lint.exe');
  if not FileExists(Old) then Exit;
  try
    ExtractTemporaryFile('drag-lint.exe');
    ExtractTemporaryFile('tree-sitter.dll');
    ExtractTemporaryFile('tree-sitter-delphi13.dll');
    ExtractTemporaryFile('tree-sitter-dfm.dll');
    ExtractTemporaryFile('vcruntime140.dll');
    HoldPlaced:= Exec(ExpandConstant('{tmp}\drag-lint.exe'), 'ide-release --seconds 900 --owner {#HoldOwner}', '',
      SW_HIDE, ewWaitUntilTerminated, Rc);
    if not Exec(ExpandConstant('{tmp}\drag-lint.exe'), 'stop-now --exe-dir "' + ExpandConstant('{app}\bin') + '" --wait 30',
      '', SW_HIDE, ewWaitUntilTerminated, Rc) then
      Log('stop-now could not be started: ' + SysErrorMessage(Rc))
    else
      Log('stop-now ended with exit code ' + IntToStr(Rc));
  except
    Log('stop-now was not run: ' + GetExceptionMessage);
  end;
end;
function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  Result:= '';
  StopRunningEngines;
  if (WizardIsComponentSelected('plugin32') or WizardIsComponentSelected('plugin64') or
      WizardIsComponentSelected('yadfot32') or WizardIsComponentSelected('yadfot64')) and IdeRunning then
    Result:= 'RAD Studio is running. Close it first: it keeps the plugin BPL loaded and locked.';
end;

{ Called by Inno on every way out of setup: finished, cancelled or failed. }
procedure DeinitializeSetup;
begin
  ReleaseHold;
end;

{ ---- settings that point at us (ask before replacing someone else's) ----- }

{ Writes Key\Value := Path when the current value is empty, dead, already Path,
  or the user agrees to replace it. A silent install never replaces a live
  value. Records the write under InstKey so the uninstaller can undo only it. }
procedure ClaimPathSetting(const Key, Value, Path, What, Marker: string);
var
  Cur: string;
  Take: Boolean;
begin
  if not RegQueryStringValue(HKCU, Key, Value, Cur) then Cur:= '';
  Take:= (Cur = '') or (CompareText(Cur, Path) = 0) or not FileExists(Cur);
  if (not Take) and not WizardSilent then
    Take:= MsgBox(What + ' currently points at' + #13#10 + Cur + #13#10#13#10 +
      'Point it at this installation instead?' + #13#10 + Path, mbConfirmation, MB_YESNO) = IDYES;
  if Take then
  begin
    RegWriteStringValue(HKCU, Key, Value, Path);
    RegWriteStringValue(HKCU, '{#InstKey}', Marker, Path);
  end
  else
    Log(What + ': kept ' + Cur);
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep <> ssPostInstall then Exit;
  WriteInstalledEngine;
  if WizardIsComponentSelected('vscode') then InstallVsCodeExtension;
  if not HaveWebView2 then
    SuppressibleMsgBox('The Microsoft Edge WebView2 Runtime is not installed, so the chart window cannot open.' + #13#10 +
      'https://developer.microsoft.com/microsoft-edge/webview2/', mbInformation, MB_OK, IDOK);
  if (WizardIsComponentSelected('plugin32') and InstallPlugin32) or (WizardIsComponentSelected('plugin64') and InstallPlugin64) then
    ClaimPathSetting('{#PlugKey}', 'ExePath', ExpandConstant('{app}\bin\drag-lint.exe'),
      'The drag-lint IDE plugin''s engine setting', 'PluginExePath');
  if WizardIsComponentSelected('yadf') then
    ClaimPathSetting('{#YadfKey}', 'ExePath', ExpandConstant('{app}\yadf\YADF.exe'),
      'The YADF.exe setting (used by drag-lint and the YADF IDE plugin)', 'YadfExePath');
end;

{ ---- uninstall ----------------------------------------------------------- }

{ ---- rule books: text the user may have edited ---------------------------- }

{ BeforeInstall of a rule book. A copy on disk that differs from the one being installed
  (edited, or from an older version) is kept beside it as <file>.bak. }
procedure KeepEditedBook(const ShippedSha: string);
var
  Dest: string;
begin
  Dest:= ExpandConstant(CurrentFileName);
  if not FileExists(Dest) or (CompareText(GetSHA256OfFile(Dest), ShippedSha) = 0) then Exit;
  if CopyFile(Dest, Dest + '.bak', False) then
    Log('kept the previous ' + Dest + ' as ' + Dest + '.bak')
  else
    Log('could not keep a copy of ' + Dest);
end;

procedure ReleaseBook(const Rel, ShippedSha: string);
var
  Path: string;
begin
  Path:= ExpandConstant('{app}\bin\') + Rel;
  if FileExists(Path) and (CompareText(GetSHA256OfFile(Path), ShippedSha) <> 0) then
    RenameFile(Path, Path + '.user.bak');
end;

{ Uninstall: an edited book is the user's file -- renamed, so the uninstaller does not delete it. }
procedure ReleaseBooks;
begin
  ReleaseBook('casts.castlib', '{#GetSHA256OfFile(CastLib)}');
  ReleaseBook('convrules\sample.rules', '{#GetSHA256OfFile(Books + "\sample.rules")}');
  ReleaseBook('convrules\BDE-to-FireDAC.rules', '{#GetSHA256OfFile(Books + "\BDE-to-FireDAC.rules")}');
  ReleaseBook('convrules\vendor\FireDAC_Migrate_BDE.rules', '{#GetSHA256OfFile(Books + "\vendor\FireDAC_Migrate_BDE.rules")}');
  ReleaseBook('convrules\vendor\FireDAC_Rename_Units.rules', '{#GetSHA256OfFile(Books + "\vendor\FireDAC_Rename_Units.rules")}');
end;

{ Asks the engines running from this install's bin folder to stand down, before any file is removed. The
  request comes from a copy in the temporary folder, which also ends the hold after the files are gone. }
procedure StopInstalledEngines;
var
  Names: array[0..4] of String;
  I, Rc: Integer;
  Engine: String;
begin
  Names[0]:= 'drag-lint.exe';
  Names[1]:= 'tree-sitter.dll';
  Names[2]:= 'tree-sitter-delphi13.dll';
  Names[3]:= 'tree-sitter-dfm.dll';
  Names[4]:= 'vcruntime140.dll';
  Engine:= ExpandConstant('{tmp}\drag-lint.exe');
  for I:= 0 to 4 do
    if not CopyFile(ExpandConstant('{app}\bin\') + Names[I], ExpandConstant('{tmp}\') + Names[I], False) then
      Log('could not copy ' + Names[I] + ' to the temporary folder');
  if not FileExists(Engine) then Exit;
  HoldPlaced:= Exec(Engine, 'ide-release --seconds 900 --owner {#HoldOwner}', '', SW_HIDE, ewWaitUntilTerminated, Rc);
  if Exec(Engine, 'stop-now --exe-dir "' + ExpandConstant('{app}\bin') + '" --wait 30', '', SW_HIDE, ewWaitUntilTerminated, Rc) then
    Log('stop-now ended with exit code ' + IntToStr(Rc))
  else
    Log('stop-now could not be started: ' + SysErrorMessage(Rc));
end;

{ The programs whose exe lies under Dir, one "name (pid n)" line each; empty when none, or when Windows
  cannot be asked. It also sees what stop-now cannot reach: serve (MCP), the editor, the console. }
function ProcessesFrom(const Dir: string): string;
var
  Wmi, Svc, Procs, Proc: Variant;
  Like: String;
  I: Integer;
begin
  Result:= '';
  Like:= AddBackslash(Dir);
  StringChangeEx(Like, '[', '[[]', True);
  StringChangeEx(Like, '\', '\\', True);
  StringChangeEx(Like, '''', '\''', True);
  try
    Wmi:= CreateOleObject('WbemScripting.SWbemLocator');
    Svc:= Wmi.ConnectServer('.', 'root\CIMV2');
    Procs:= Svc.ExecQuery('SELECT Name, ProcessId FROM Win32_Process WHERE ExecutablePath LIKE ''' + Like + '%''');
    for I:= 0 to Procs.Count - 1 do
    begin
      Proc:= Procs.ItemIndex(I);
      Result:= Result + Proc.Name + ' (pid ' + IntToStr(Proc.ProcessId) + ')' + #13#10;
    end;
  except
    Log('the running programs could not be listed: ' + GetExceptionMessage);
  end;
end;

{ Returning False here removes nothing: better than a folder that is left half full. }
function InitializeUninstall: Boolean;
var
  Left: String;
begin
  Result:= True;
  if IdeRunning then
  begin
    SuppressibleMsgBox('RAD Studio is running. Close it first: it keeps the plugin BPL loaded and locked.', mbError, MB_OK, IDOK);
    Result:= False;
    Exit;
  end;
  StopInstalledEngines;
  Left:= ProcessesFrom(ExpandConstant('{app}\bin'));
  if Left <> '' then
  begin
    Log('uninstall refused, still running from this install: ' + Left);
    SuppressibleMsgBox('These programs still run from this installation and could not be stopped:' + #13#10#13#10 +
      Left + #13#10 + 'Close them and run uninstall again. Nothing was removed.', mbError, MB_OK, IDOK);
    ReleaseHold;
    Result:= False;
  end;
end;

procedure DeinitializeUninstall;
begin
  ReleaseHold;
end;

function WeRegisteredProtocol: Boolean;
var
  By: string;
begin
  Result:= RegQueryStringValue(HKCU, '{#InstKey}', 'ProtocolRegisteredBy', By) and
           (CompareText(By, ExpandConstant('{app}')) = 0);
end;

{ Removes Key\Value only when it still holds the path we wrote. }
procedure ReleasePathSetting(const Key, Value, Marker: string);
var
  Ours, Cur: string;
begin
  if not RegQueryStringValue(HKCU, '{#InstKey}', Marker, Ours) then Exit;
  if RegQueryStringValue(HKCU, Key, Value, Cur) and (CompareText(Cur, Ours) = 0) then
    RegDeleteValue(HKCU, Key, Value);
  RegDeleteValue(HKCU, '{#InstKey}', Marker);
end;

{ Undo what InstallVsCodeExtension and WriteInstalledEngine did, only where it was this install. }
procedure ReleaseVsCode;
var
  By, Code: string;
  Engine: TArrayOfString;
  R: Integer;
  Marker: string;
begin
  if RegQueryStringValue(HKCU, '{#InstKey}', 'VsCodeExtension', By) and (CompareText(By, ExpandConstant('{app}')) = 0) then
  begin
    Code:= VsCodeCmd;
    if Code <> '' then
      Exec(ExpandConstant('{cmd}'), '/c ""' + Code + '" --uninstall-extension drag-lint.drag-lint"', '', SW_HIDE, ewWaitUntilTerminated, R);
    RegDeleteValue(HKCU, '{#InstKey}', 'VsCodeExtension');
  end;
  Marker:= ExpandConstant('{localappdata}\drag-lint\installed-engine');
  if LoadStringsFromFile(Marker, Engine) and (GetArrayLength(Engine) > 0) and
     (Pos(Lowercase(ExpandConstant('{app}\')), Lowercase(Engine[0])) > 0) then
    DeleteFile(Marker);
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usUninstall then ReleaseBooks;
  if CurUninstallStep = usUninstall then ReleaseVsCode;
  if CurUninstallStep <> usPostUninstall then Exit;
  ReleasePathSetting('{#PlugKey}', 'ExePath', 'PluginExePath');
  ReleasePathSetting('{#YadfKey}', 'ExePath', 'YadfExePath');
  RegDeleteKeyIfEmpty(HKCU, '{#InstKey}');
  RegDeleteKeyIfEmpty(HKCU, 'Software\drag-lint');
end;
