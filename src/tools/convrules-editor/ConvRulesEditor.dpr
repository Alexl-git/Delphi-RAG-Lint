program ConvRulesEditor;

{ Standalone visual editor for drag-lint conversion.rules DSL files.
  A front-end to the existing conversion engine -- it authors/edits the rules
  file that `drag-lint convert-apply` consumes; it does NOT convert. }

uses
  DRagLint.Core.EngineDlls in '..\..\core\DRagLint.Core.EngineDlls.pas', { MSG312: no box of Windows about a damaged DLL }
  DRagLint.Core.Model in '..\..\core\DRagLint.Core.Model.pas',
  DRagLint.UI.CmdHelp in '..\..\common\DRagLint.UI.CmdHelp.pas',
  System.SysUtils
  , System.Classes
  , System.IOUtils
  , System.Win.Registry
  , Winapi.Windows
  , Vcl.Forms
  , Vcl.Themes
  , Vcl.Styles
  , DRagLint.UI.Theme in '..\..\common\DRagLint.UI.Theme.pas'
  , DragLint.Plugin.ThemeHook in '..\..\delphi-plugin\DragLint.Plugin.ThemeHook.pas'
  , DragLint.Plugin.WindowFit in '..\..\delphi-plugin\DragLint.Plugin.WindowFit.pas'
  , ConvRules.Theme in 'ConvRules.Theme.pas'
  , ConvRules.Model in 'ConvRules.Model.pas'
  , ConvRules.TextEncoding in 'ConvRules.TextEncoding.pas'
  , ConvRules.Glyph in 'ConvRules.Glyph.pas'
  , ConvRules.Units in 'ConvRules.Units.pas'
  , ConvRules.Casts in 'ConvRules.Casts.pas'
, ConvRules.ConvCatalog in 'ConvRules.ConvCatalog.pas'
  , DRagLint.Core.PageHint in '..\..\core\DRagLint.Core.PageHint.pas'
  , DRagLint.Core.SourcePages in '..\..\core\DRagLint.Core.SourcePages.pas'
  , DRagLint.Core.Encoding in '..\..\core\DRagLint.Core.Encoding.pas'
  , DRagLint.Core.FormText in '..\..\core\DRagLint.Core.FormText.pas'
  , DRagLint.Core.JobObject in '..\..\core\DRagLint.Core.JobObject.pas'
  , DRagLint.Convert.CastLib in '..\..\report\DRagLint.Convert.CastLib.pas'
  , DRagLint.Convert.GlyphExpr in '..\..\report\DRagLint.Convert.GlyphExpr.pas'
  , ConvRules.Engine in 'ConvRules.Engine.pas'
  , ConvRules.EngineProgress in 'ConvRules.EngineProgress.pas'
  , ConvRules.EngineWait in 'ConvRules.EngineWait.pas'
  , ConvRules.Platform in 'ConvRules.Platform.pas'
  , ConvRules.StatusLine in 'ConvRules.StatusLine.pas'
  , ConvRules.BlockFile in 'ConvRules.BlockFile.pas'
  , ConvRules.BlockOps in 'ConvRules.BlockOps.pas'
  , ConvRules.WorkingSet in 'ConvRules.WorkingSet.pas'
  , ConvRules.CurationForm in 'ConvRules.CurationForm.pas'
  , ConvRules.Usage in 'ConvRules.Usage.pas'
  , ConvRules.Mappings in 'ConvRules.Mappings.pas'
  , ConvRules.MappingForm in 'ConvRules.MappingForm.pas'
  , ConvRules.OpenSourceClient in 'ConvRules.OpenSourceClient.pas'
  , ConvRules.FormTypes in 'ConvRules.FormTypes.pas'
  , ConvRules.RuleCatalog in 'ConvRules.RuleCatalog.pas'
  , ConvRules.SkipList in 'ConvRules.SkipList.pas'
  , ConvRules.RuleChooser in 'ConvRules.RuleChooser.pas'
  , ConvRules.UnitPick in 'ConvRules.UnitPick.pas'
  , ConvRules.UnitPicker in 'ConvRules.UnitPicker.pas'
  , ConvRules.UsesHarvest in 'ConvRules.UsesHarvest.pas'
  , ConvRules.UnitStatus in 'ConvRules.UnitStatus.pas'
  , ConvRules.UnitMask in 'ConvRules.UnitMask.pas'
  , ConvRules.WorkList in 'ConvRules.WorkList.pas'
  , ConvRules.ConvertRun in 'ConvRules.ConvertRun.pas'
  , DRagLint.Core.DirWalk in '..\..\core\DRagLint.Core.DirWalk.pas'
  , DRagLint.Core.ThreadEnd in '..\..\core\DRagLint.Core.ThreadEnd.pas'
  , ConvRules.ConvertRequest in 'ConvRules.ConvertRequest.pas'
  , ConvRules.ConvertBatch in 'ConvRules.ConvertBatch.pas'
  , ConvRules.ConvertRunner in 'ConvRules.ConvertRunner.pas'
  , ConvRules.ConvertRerun in 'ConvRules.ConvertRerun.pas'
  , ConvRules.ConvertEncoding in 'ConvRules.ConvertEncoding.pas'
  , ConvRules.Inheritance in 'ConvRules.Inheritance.pas'
  , ConvRules.InheritanceEngine in 'ConvRules.InheritanceEngine.pas'
  , ConvRules.AncestorOrder in 'ConvRules.AncestorOrder.pas'
  , ConvRules.InputGate in 'ConvRules.InputGate.pas'
  , ConvRules.OutputEncoding in 'ConvRules.OutputEncoding.pas'
  , ConvRules.CapabilityProbe in 'ConvRules.CapabilityProbe.pas'
  , ConvRules.DropTarget in 'ConvRules.DropTarget.pas'
  , ConvRules.ConvertTab in 'ConvRules.ConvertTab.pas'
  , ConvRules.WorkListTab in 'ConvRules.WorkListTab.pas'
  , ConvRules.ValidateScope in 'ConvRules.ValidateScope.pas'
  , ConvRules.GlyphForm in 'ConvRules.GlyphForm.pas'
  , ConvRules.QualifyFix in 'ConvRules.QualifyFix.pas'
  , ConvRules.QualifyForm in 'ConvRules.QualifyForm.pas'
  , ConvRules.MigrateRules in 'ConvRules.MigrateRules.pas'
  , ConvRules.Migrate in 'ConvRules.Migrate.pas'
  , ConvRules.RuleChains in 'ConvRules.RuleChains.pas'
  , ConvRules.MigrateRun in 'ConvRules.MigrateRun.pas'
  , ConvRules.MigrateForm in 'ConvRules.MigrateForm.pas'
  , ConvRules.ChainForm in 'ConvRules.ChainForm.pas'
  , ConvRules.MembersPanel in 'ConvRules.MembersPanel.pas'
  , ConvRules.MainForm in 'ConvRules.MainForm.pas'
  ;

{$R '..\..\common\DRagLint.UI.Dpi.res'}

{ VCL styles (Windows11 Modern Light / Dark): linked by the shared DRagLint.UI.Theme
  (src\common\DRagLint.UI.Styles.res, 2.5 EXETHEME25). This program no longer links
  ConvRulesEditorStyles.res: the same style names twice would collide in TStyleManager. }

{ Resolve the drag-lint exe: next to this editor (both deploy to dll-win64), else the one
  of the source checkout this editor was built in, else the one on PATH. }
function ResolveDragLintExe: string;
var
  Dir: string;
begin
  Dir:= ExtractFilePath(ParamStr(0));
  Result:= TPath.Combine(Dir, 'drag-lint.exe');
  if TFile.Exists(Result) then
    Exit;
  while (Dir <> '') and not SameText(Dir, ExtractFileDir(Dir)) do
  begin
    Dir:= ExtractFileDir(Dir);
    Result:= TPath.Combine(Dir, 'third_party\dll-win64\drag-lint.exe');
    if TFile.Exists(Result) then
      Exit;
  end;
  Result:= 'drag-lint.exe'; // rely on PATH
end;

{ The folder of the platform libraries, asked from the engine; '' when it knows none, then the type lists stay empty
  and the editor says which index it could not open. }
function ResolveLibDir(const AExe: string): string; // dl:ok dpr-declares-routine@560e -- REVIEWED 2026-12-25 INT27: beside the other start-up lookups of this program file
begin
  Result:= '';
  if not TFile.Exists(AExe) then
    Exit;
  var Engine:= TEngineAdapter.Create(AExe, []);
  try
    var Answer: string;
    for var Platform in ['Win64', 'Win32'] do
    begin
      Engine.PlatformLibraryOutput(Platform, Answer);
      Result:= LibDirFromEngine(Answer);
      if Result <> '' then
        Exit;
    end;
  finally
    Engine.Free;
  end;
end;

{ Resolve the shipped .castlib: next to this editor (co-deployed), else the repo
  default under docs\examples\convrules, else '' (class casts unavailable). }
function ResolveCastLib: string;
var
  Dir: string;
begin
  Dir:= ExtractFilePath(ParamStr(0));
  Result:= TPath.Combine(Dir, 'casts.castlib'); // (1) beside exe
  if TFile.Exists(Result) then
    Exit;
  Result:= TPath.GetFullPath(TPath.Combine(Dir, // (2) repo docs
      '..\..\docs\examples\convrules\casts.castlib'));
  if TFile.Exists(Result) then
    Exit;
  Result:= ''; // (3) none
end; // function

{ Command line:
    --from-platform win32|win64|both   which library the FROM picker resolves against
    --to-platform   win32|win64|both   ditto for the TO picker
    --form <path>                      a .dfm/.pas to load at start-up; its sibling
                                       is loaded too, and its folder seeds the
                                       Open-form dialog
    --project-db <path>                override the project index below; when absent
                                       and --convert-request is given, the request's
                                       project_db is ADOPTED (AdoptedProjectDb), else
                                       the built-in ProjectDb
    --convert-request <file>           the IDE's convert-request/1 file: after the
                                       window shows, the Convert tab lists its unit,
                                       checks the matching books and shows the scope
                                       (never runs it; never deletes the file)
    --rules-folder <dir>               the rules folder for a --convert-request whose
                                       file has no rules_folder
    --write-capabilities <file>        write editor-capabilities/1 to <file> and exit
                                       (0 written, 1 not) -- no window, no engine child

  The library index directory and the project index. The FROM/TO platform (each
  selectable via --from-platform / --to-platform, default FROM=Win64, TO=Win64)
  picks which library-Win32/Win64.sqlite each side draws types from; the project
  DB is always-on and additive (project units + project-declared types).
  FROM defaulted to Both until 2026-07-29; library-Win32.sqlite is a 9.5 MB
  fragment that adds no names Win64 lacks, so the union only risked shadowing the
  healthy index (proptree resolves from the first --db that answers). }
const
  { The project index carrying the app's OWN forms and types. It MOVED on
    2026-08-09: indexes are now one DB per project inside that project's own
    _D-RAG folder, and the old shared project database was
    DELETED. This constant still named that dead path, so project-declared types
    resolved against nothing and showed up as unindexed. Override with
    --project-db (or launch with --convert-request) for a real project; the built-in
    value is a neutral example (1.54.1: no private path in a shipped binary). }
  ProjectDb = 'C:\Code\MyApp\_D-RAG\MyApp.sqlite';

  { Parse --from-platform / --to-platform (case-insensitive win32|win64|both).
  Absent -> ADefault, which the caller passes as DEFAULT_FROM_PLATFORM /
  DEFAULT_TO_PLATFORM. Scans flag/value pairs positionally. }
function ArgPlatform(const AFlag: string; ADefault: TConvPlatform): TConvPlatform;
var
  i: Integer;
begin
  Result:= ADefault;
  for i:= 1 to ParamCount - 1 do
    if SameText(ParamStr(i), AFlag) then
      Exit(ParsePlatform(ParamStr(i + 1), ADefault));
end;

{ The value following AFlag on the command line; '' when the flag is absent or is
  the last argument. Used by --form, --project-db, --convert-request,
  --rules-folder and --write-capabilities. }
function ArgValue(const AFlag: string): string;
var
  i: Integer;
begin
  Result:= '';
  for i:= 1 to ParamCount - 1 do
    if SameText(ParamStr(i), AFlag) then
      Exit(Trim(ParamStr(i + 1)));
end;

{ Highest installed BDS version key, e.g. '37.0'. '' when none is present. }
function HighestBdsVersion: string;
var
  Reg : TRegistry  ;
  Keys: TStringList;
  i   : Integer    ;
  Best: Double     ;
  v   : Double     ;
begin
  Result:= '';
  Best:= -1;
  Reg:= TRegistry.Create(KEY_READ);
  Keys:= TStringList.Create;
  try
    Reg.RootKey:= HKEY_CURRENT_USER;
    if Reg.OpenKeyReadOnly('Software\Embarcadero\BDS') then
    begin
      Reg.GetKeyNames(Keys);
      for i:= 0 to Keys.Count - 1 do
        if TryStrToFloat(Keys[i], v, TFormatSettings.Invariant) and (v > Best) then
        begin
          Best:= v;
          Result:= Keys[i];
        end;
    end;
  finally
    Keys.Free;
    Reg.Free;
  end; // try
end; // function

{ The IDE's own theme name, '' when unreadable. '' resolves to light -- see
  ConvRules.Theme.IdeThemeToMode for why that is the safe default. }
function ReadIdeTheme: string;
var
  Reg: TRegistry;
  Ver: string   ;
begin
  Result:= '';
  Ver   := HighestBdsVersion;
  if Ver = '' then
    Exit;
  Reg:= TRegistry.Create(KEY_READ);
  try
    Reg.RootKey:= HKEY_CURRENT_USER;
    if Reg.OpenKeyReadOnly('Software\Embarcadero\BDS\' + Ver + '\Theme') then
      if Reg.ValueExists('Theme') then
        Result:= Reg.ReadString('Theme');
  finally
    Reg.Free;
  end;
end; // function

{ The user's stored theme preference; tpFollowIde when absent or unrecognised.
  Written back by the form's View > Theme menu (TConvRulesForm.SetThemePref). }
function ReadThemePref: TThemePref;
var
  Reg: TRegistry;
begin
  Result:= tpFollowIde;
  Reg:= TRegistry.Create(KEY_READ);
  try
    Reg.RootKey:= HKEY_CURRENT_USER;
    if Reg.OpenKeyReadOnly(EDITOR_REG_KEY  ) then
    if Reg.ValueExists    (EDITOR_REG_THEME) then
        Result:= StrToThemePref(Reg.ReadString(EDITOR_REG_THEME), tpFollowIde);
  finally
    Reg.Free;
  end;
end; // function

{ The --convert-request file's text, for AdoptedProjectDb only; '' when there is
  no request or it cannot be read (the form reports that when it applies it). }
function RequestTextForAdoption(const APath: string): string;
begin
  Result:= '';
  if APath = '' then
    Exit;
  try
    Result:= TFile.ReadAllText(APath, TEncoding.UTF8);
  except
    on Exception do
      Result:= ''; // the form's ApplyConvertRequest names the read failure in red
  end; // try
end;

{ AdoptedProjectDb's file probe: a request's project_db is adopted only when it exists. }
function FileExistsProbe(APath: string): Boolean; // TFunc's own shape: no const
begin
  Result:= TFile.Exists(APath);
end;

{ The command line of --help; the header comment above the constants has the details of each switch. }
function CmdSpec: TDLCmdSpec; // dl:ok dpr-declares-routine@63b5 -- REVIEWED 2026-12-25 HINTS27: beside the other command line readers of this program file
begin
  Result.Tool:= 'ConvRulesEditor';
  Result.ValueSwitches:= ['--from-platform', '--to-platform', '--form', '--project-db', '--convert-request',
    '--rules-folder', '--write-capabilities'];
  Result.FlagSwitches:= nil;
  Result.Help:= 'Usage: ConvRulesEditor [<rules file>] [switches]' + sLineBreak +
    'The editor of component conversion rules.' + sLineBreak +
    '  --from-platform win32|win64|both, --to-platform win32|win64|both' + sLineBreak +
    '  --form <file.dfm|.pas>      a form to load at start' + sLineBreak +
    '  --project-db <index.sqlite> the project index' + sLineBreak +
    '  --convert-request <file>    the request file of the IDE plugin' + sLineBreak +
    '  --rules-folder <folder>     rules folder of such a request' + sLineBreak +
    '  --write-capabilities <file> write what this editor can do and exit';
end;

var
  Form: TConvRulesForm;
  CmdExit: Integer;
begin
  if HandleCmdLine(CmdSpec, CmdExit) then
  begin
    ExitCode:= CmdExit;
    Exit;
  end;  // --write-capabilities <file>: the IDE plugin's probe. Answered before any
  // window or engine child exists, so an old build (which opens its window
  // instead) and a new one are told apart by the file appearing within seconds.
  if ArgValue('--write-capabilities') <> '' then
  begin
    ExitCode:= WriteCapabilitiesFile(ArgValue('--write-capabilities'));
    Exit;
  end;
  // Config the globals BEFORE CreateForm (the form's constructor reads them).
  GEditorExe   := ResolveDragLintExe;
  GEditorLibDir:= ResolveLibDir(GEditorExe);
  GEditorConvertRequest:= ArgValue('--convert-request');
  GEditorRulesFolderArg:= ArgValue('--rules-folder');
  // An explicit --project-db wins; a request launch without one adopts the
  // request's project_db instead of the built-in default -- only when that file exists.
  GEditorProjectDb:= AdoptedProjectDb(ArgValue('--project-db'), RequestTextForAdoption(GEditorConvertRequest), ProjectDb, FileExistsProbe);
  GEditorFormPath:= ArgValue('--form');
  GEditorCastLib:= ResolveCastLib;
  GEditorFromPlatform:= ArgPlatform('--from-platform', DEFAULT_FROM_PLATFORM);
  GEditorToPlatform  := ArgPlatform('--to-platform'  , DEFAULT_TO_PLATFORM  );
  // Theme: read the IDE's setting and the stored preference here, so the form's
  // constructor can apply the resolved mode before anything is painted.
  GEditorIdeTheme := ReadIdeTheme;
  GEditorThemePref:= ReadThemePref;
  Application.Initialize;
  // EXETHEME25: --theme light|dark (the IDE plugin passes the IDE's mode) overrides
  // the IDE registry read above, so View > Theme > Follow IDE follows the switch.
  TDLTheme.Init;
  if TDLTheme.ModeForced then
    GEditorIdeTheme:= if TDLTheme.Mode = dtmDark then 'Dark' else 'Light';
  Application.Title            := 'ConvRulesEditor';
  Application.MainFormOnTaskbar:= True;
  // CreateForm makes this the MainForm -> Application.Run's loop stays alive
  // (a manually-shown CreateNew form does not, and Run returns immediately).
  Application.CreateForm(TConvRulesForm, Form);
  // Open a file passed on the command line -- but only when ParamStr(1) is a real
  // path, not a '--flag' or a platform-flag value, so mixing a file with the
  // platform flags does not misfire. (A file after the flags is not auto-opened;
  // launch with the file first, or flags only.)
  if (ParamCount >= 1) and (not ParamStr(1).StartsWith('--'))
     and (not SameText(ParamStr(1), 'win32')) and (not SameText(ParamStr(1), 'win64'))
     and (not SameText(ParamStr(1), 'both')) then
  try
    Form.LoadFile(ParamStr(1));
  except
    on E: Exception do
    begin
      // GUILOCK: Application.MessageBox runs a native loop that never calls Application.OnMessage; run it through
      // RunNativeDialog so NativeLoopVerdict refuses a command posted under it (dlggap), as for every native dialog.
      var LText: string:= 'Could not open ' + ParamStr(1) + #13#10 + E.ClassName + ': ' + E.Message;
      RunNativeDialog(function: Boolean
        begin
          Application.MessageBox(PChar(LText), 'ConvRulesEditor', 0);
          Result:= True;
        end);
    end;
  end;
  // C12: the --convert-request runs after the file above has loaded (LoadFile may pump).
  Form.PostPendingRequest;
  Application.Run;
end. // begin
