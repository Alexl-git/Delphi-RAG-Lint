program dl_console;

{ dl-console.exe -- the DL Console: a window for every drag-lint command, for users without the IDE plugin.
  Plain VCL (it builds in Delphi Community Edition) and it only SPAWNS drag-lint.exe.
    dl-console.exe [--project <x.dproj|x.dpr|x.dpk>] [--engine <drag-lint.exe>] [--test-names]
  --state <file> keeps the recent projects, the last project and the commands per project there (default:
  %LOCALAPPDATA%\DragLint\console-history.json; a --test-names run without --state keeps nothing).
  --save-to <file>, --commands <file>, --url-log <file>: for scripted tests (Save output without a dialog, a command list
  instead of the one beside the engine, addresses of the "?" buttons written to a file instead of opening a browser).
  --open-with "<cmd FILE LINE>" (FILE and LINE written as placeholders in curly braces) is the editor a double click on a row of a --json list opens (default: the shells open verb, no line);
  --open-log <file> appends file:line there instead (GUI tests).
  --show "<drag-lint command>" runs a command that only reads and shows its answer in the right tab (DRagLint.Console.Show);
  --view-host <drag-lint-view.exe> takes that chart viewer instead of the one beside the console or the engine.
  --test-names marks every control with the window property 'dl:<name>' for the GUI tests; it also turns the EurekaLog
  error dialog off (the report is written, the process ends with exit code 3).
  Error reports (EurekaLog, DRagLint.Console.ErrorReport): %LOCALAPPDATA%\drag-lint\logs\dl-console-<yyyymmdd>.el, or the folder of
  --error-log-dir <dir>. --test-raise raises a deliberate exception once the window is up (the error report test).
  Built by build\build_dl_console.bat: msbuild, then ecc32 --el_alter_exe injects dl-console.eof; without that step the exe
  does not start. EurekaLog is optional (v230 ELCOND23): its units and the EUREKALOG define are in only when the msbuild
  property / environment variable DL_EUREKALOG is 1 (the bat sets it when ecc32 is installed); without it the exe is plain VCL.
  dl-console-app.res is checked in (manifest: themed controls, per-monitor DPI, and the version info = DRAGLINT_VERSION); it is
  rewritten from dl-console-app.rc by build\make_console_res.ps1 on every build_dl_console.bat run.
  It is NOT called dl-console.res: msbuild writes a file of that name itself on every build. }

uses
  DRagLint.Core.EngineDlls in '..\..\core\DRagLint.Core.EngineDlls.pas', { MSG312: no box of Windows about a damaged DLL }
  DRagLint.Core.DirWalk in '..\..\core\DRagLint.Core.DirWalk.pas',
  {$IFDEF DL_EUREKALOG}
  EMemLeaks,
  EResLeaks,
  EDebugExports,
  EFixSafeCallException,
  EMapWin32,
  EAppVCL,
  EDialogWinAPIEurekaLogDetailed,
  DRagLint.Core.EurekaLogStart in '..\..\core\DRagLint.Core.EurekaLogStart.pas', { directly before ExceptionLog7: no thread at the start }
  ExceptionLog7,
  DRagLint.Core.EurekaLogStarted in '..\..\core\DRagLint.Core.EurekaLogStarted.pas', { directly behind it }
  {$ENDIF DL_EUREKALOG}
  Vcl.Forms,
  DRagLint.UI.Theme in '..\..\common\DRagLint.UI.Theme.pas',
  DRagLint.Core.PageHint in '..\..\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\..\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\..\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.EditorArgs in '..\..\core\DRagLint.Core.EditorArgs.pas',
  DRagLint.Core.FormText in '..\..\core\DRagLint.Core.FormText.pas',
  DRagLint.Core.ThreadJoin in '..\..\core\DRagLint.Core.ThreadJoin.pas',
  DRagLint.Core.OutputEncoding in '..\..\core\DRagLint.Core.OutputEncoding.pas',
  DRagLint.Core.ControlChannel in '..\..\core\DRagLint.Core.ControlChannel.pas',
  DRagLint.Core.EngineHold in '..\..\core\DRagLint.Core.EngineHold.pas',
  DRagLint.Core.JobObject in '..\..\core\DRagLint.Core.JobObject.pas',
  DRagLint.Core.StallJudge in '..\..\core\DRagLint.Core.StallJudge.pas',
  DragLint.Plugin.ProcRun in '..\..\delphi-plugin\DragLint.Plugin.ProcRun.pas',
  DragLint.Plugin.HelpIndex in '..\..\delphi-plugin\DragLint.Plugin.HelpIndex.pas',
  DragLint.Plugin.CommandSearch in '..\..\delphi-plugin\DragLint.Plugin.CommandSearch.pas',
  DRagLint.Console.ErrorReport in 'DRagLint.Console.ErrorReport.pas',
  DRagLint.Console.Model in 'DRagLint.Console.Model.pas',
  DRagLint.Console.Engine in 'DRagLint.Console.Engine.pas',
  DRagLint.Console.Runner in 'DRagLint.Console.Runner.pas',
  DRagLint.Console.Rpc in 'DRagLint.Console.Rpc.pas',
  DRagLint.Console.McpForms in 'DRagLint.Console.McpForms.pas',
  DRagLint.Console.McpTab in 'DRagLint.Console.McpTab.pas',
  DRagLint.Console.RuleDraft in 'DRagLint.Console.RuleDraft.pas',
  DRagLint.Console.RuleTab in 'DRagLint.Console.RuleTab.pas',
  DRagLint.Console.Ui in 'DRagLint.Console.Ui.pas',
  DRagLint.Console.Catalog in 'DRagLint.Console.Catalog.pas',
  DRagLint.Console.Writes in 'DRagLint.Console.Writes.pas',
  DRagLint.Console.Confirm in 'DRagLint.Console.Confirm.pas',
  DRagLint.Console.History in 'DRagLint.Console.History.pas',
  DRagLint.Console.Help in 'DRagLint.Console.Help.pas',
  DragLint.Plugin.HostContext in '..\..\delphi-plugin\DragLint.Plugin.HostContext.pas',
  DRagLint.Console.SettingsTab in 'DRagLint.Console.SettingsTab.pas',
  DRagLint.Console.HostContext in 'DRagLint.Console.HostContext.pas',
  DragLint.Plugin.OptionsFrames in '..\..\delphi-plugin\DragLint.Plugin.OptionsFrames.pas' {DLPageFrame: TFrame},
  DragLint.Plugin.RuleSubjects in '..\..\delphi-plugin\DragLint.Plugin.RuleSubjects.pas',
  DragLint.Plugin.RuleListModel in '..\..\delphi-plugin\DragLint.Plugin.RuleListModel.pas',
  DragLint.Plugin.RuleExamples in '..\..\delphi-plugin\DragLint.Plugin.RuleExamples.pas',
  DragLint.Plugin.RuleList in '..\..\delphi-plugin\DragLint.Plugin.RuleList.pas',
  DragLint.Plugin.RuleDetails in '..\..\delphi-plugin\DragLint.Plugin.RuleDetails.pas',
  DragLint.Plugin.LintOptionsFrame in '..\..\delphi-plugin\DragLint.Plugin.LintOptionsFrame.pas',
  DragLint.Plugin.RulesOptionsPage in '..\..\delphi-plugin\DragLint.Plugin.RulesOptionsPage.pas',
  DRagLint.Console.ProjectBar in 'DRagLint.Console.ProjectBar.pas' {DLProjectBar: TFrame},
  DRagLint.Console.CommandList in 'DRagLint.Console.CommandList.pas' {DLCommandList: TFrame},
  DRagLint.Console.SearchBox in 'DRagLint.Console.SearchBox.pas' {DLSearchBox: TFrame},
  DRagLint.Console.ParamForm in 'DRagLint.Console.ParamForm.pas' {DLParamForm: TFrame},
  DRagLint.Console.RunPanel in 'DRagLint.Console.RunPanel.pas' {DLRunPanel: TFrame},
  DRagLint.Console.Results in 'DRagLint.Console.Results.pas',
  DRagLint.Charts.DocInsight in '..\..\charts\DRagLint.Charts.DocInsight.pas',
  DRagLint.CodeMap.Steps in '..\..\charts\DRagLint.CodeMap.Steps.pas',
  DragLint.Plugin.CmdQuote in '..\..\delphi-plugin\DragLint.Plugin.CmdQuote.pas',
  DragLint.Plugin.HintText in '..\..\delphi-plugin\DragLint.Plugin.HintText.pas',
  DragLint.Plugin.ThemeHook in '..\..\delphi-plugin\DragLint.Plugin.ThemeHook.pas',
  DragLint.Plugin.WindowFit in '..\..\delphi-plugin\DragLint.Plugin.WindowFit.pas',
  DragLint.Plugin.OpenSourcePath in '..\..\delphi-plugin\DragLint.Plugin.OpenSourcePath.pas',
  DragLint.Plugin.ReportText in '..\..\delphi-plugin\DragLint.Plugin.ReportText.pas',
  DragLint.Plugin.ChartHost in '..\..\delphi-plugin\DragLint.Plugin.ChartHost.pas',
  DragLint.Plugin.ChartView in '..\..\delphi-plugin\DragLint.Plugin.ChartView.pas',
  DRagLint.Console.OpenAt in 'DRagLint.Console.OpenAt.pas',
  DRagLint.Console.Show in 'DRagLint.Console.Show.pas',
  DRagLint.Console.ChartsTab in 'DRagLint.Console.ChartsTab.pas',
  DRagLint.Console.Question in 'DRagLint.Console.Question.pas',
  DRagLint.Console.FileFacts in 'DRagLint.Console.FileFacts.pas',
  DRagLint.Console.RowView in 'DRagLint.Console.RowView.pas',
  DragLint.Plugin.LogPaths in '..\..\delphi-plugin\DragLint.Plugin.LogPaths.pas',
  DragLint.Plugin.LspStderr in '..\..\delphi-plugin\DragLint.Plugin.LspStderr.pas',
  DragLint.Plugin.LspWriteQueue in '..\..\delphi-plugin\DragLint.Plugin.LspWriteQueue.pas',
  DragLint.Plugin.LspClient.Transport in '..\..\delphi-plugin\DragLint.Plugin.LspClient.Transport.pas',
  DragLint.Plugin.LspClient.Requests in '..\..\delphi-plugin\DragLint.Plugin.LspClient.Requests.pas',
  DragLint.Plugin.LspClient in '..\..\delphi-plugin\DragLint.Plugin.LspClient.pas',
  DragLint.Plugin.CallView in '..\..\delphi-plugin\DragLint.Plugin.CallView.pas',
  DragLint.Plugin.CallViewLsp in '..\..\delphi-plugin\DragLint.Plugin.CallViewLsp.pas',
  DragLint.Plugin.CallViewPanel in '..\..\delphi-plugin\DragLint.Plugin.CallViewPanel.pas',
  DRagLint.Console.CallView in 'DRagLint.Console.CallView.pas',
  DRagLint.Console.FormatPage in 'DRagLint.Console.FormatPage.pas',
  DRagLint.Console.FileTab in 'DRagLint.Console.FileTab.pas',
  DRagLint.Report.FormCheckName in '..\..\report\DRagLint.Report.FormCheckName.pas',
  DRagLint.Console.FormCheckData in 'DRagLint.Console.FormCheckData.pas',
  DRagLint.Console.FormCheck in 'DRagLint.Console.FormCheck.pas' {DLFormCheckPage: TFrame},
  DRagLint.Console.Handover in 'DRagLint.Console.Handover.pas',
  DRagLint.Console.IndexWatch in 'DRagLint.Console.IndexWatch.pas',
  DRagLint.Console.Editors in 'DRagLint.Console.Editors.pas',
  DRagLint.Console.MainForm in 'DRagLint.Console.MainForm.pas' {DLConsoleForm},
  DRagLint.Core.Model in '..\..\core\DRagLint.Core.Model.pas',
  DRagLint.UI.CmdHelp in '..\..\common\DRagLint.UI.CmdHelp.pas',
  DRagLint.Core.JsonFile in '..\..\core\DRagLint.Core.JsonFile.pas',
  DRagLint.Core.StudioEnv in '..\..\core\DRagLint.Core.StudioEnv.pas',
  DRagLint.Hover.Contrast in '..\..\core\DRagLint.Hover.Contrast.pas',
  DragLint.Plugin.CliAsync in '..\..\delphi-plugin\DragLint.Plugin.CliAsync.pas',
  DragLint.Plugin.Dialogs in '..\..\delphi-plugin\DragLint.Plugin.Dialogs.pas',
  DragLint.Plugin.ExeResolver in '..\..\delphi-plugin\DragLint.Plugin.ExeResolver.pas',
  DragLint.Plugin.Help in '..\..\delphi-plugin\DragLint.Plugin.Help.pas',
  DragLint.Plugin.ManifestPaths in '..\..\delphi-plugin\DragLint.Plugin.ManifestPaths.pas',
  DragLint.Plugin.PlugUiCore in '..\..\delphi-plugin\DragLint.Plugin.PlugUiCore.pas',
  DragLint.Plugin.Settings in '..\..\delphi-plugin\DragLint.Plugin.Settings.pas',
  DragLint.Plugin.Telemetry in '..\..\delphi-plugin\DragLint.Plugin.Telemetry.pas',
  DragLint.Plugin.UnsavedPolicy in '..\..\delphi-plugin\DragLint.Plugin.UnsavedPolicy.pas',
  DRagLint.Index.Manifest in '..\..\index\DRagLint.Index.Manifest.pas',
  DRagLint.Lint.Config in '..\..\lint\DRagLint.Lint.Config.pas',
  DRagLint.Lint.ConfigWriter in '..\..\lint\DRagLint.Lint.ConfigWriter.pas',
  DRagLint.Project.OwnRoots in '..\..\project\DRagLint.Project.OwnRoots.pas',
  DRagLint.Project.Resolver in '..\..\project\DRagLint.Project.Resolver.pas',
  DRagLint.Project.Settings in '..\..\project\DRagLint.Project.Settings.pas',
  DragLint.Plugin.FileHolder in '..\..\delphi-plugin\DragLint.Plugin.FileHolder.pas',
  DragLint.Plugin.SettingsStamp in '..\..\delphi-plugin\DragLint.Plugin.SettingsStamp.pas',
  DragLint.Plugin.UnreadStrip in '..\..\delphi-plugin\DragLint.Plugin.UnreadStrip.pas',
  DragLint.Plugin.TreeSelection in '..\..\delphi-plugin\DragLint.Plugin.TreeSelection.pas',
  DragLint.Plugin.MessageLoop in '..\..\delphi-plugin\DragLint.Plugin.MessageLoop.pas',
  DRagLint.Core.RuleFiles in '..\..\core\DRagLint.Core.RuleFiles.pas',
  DRagLint.Lint.Compliance in '..\..\lint\DRagLint.Lint.Compliance.pas',
  DRagLint.Core.DelphiName in '..\..\core\DRagLint.Core.DelphiName.pas',
  DRagLint.Core.NameRegEx in '..\..\core\DRagLint.Core.NameRegEx.pas',
  DRagLint.Project.LegacyOptions in '..\..\project\DRagLint.Project.LegacyOptions.pas',
  DRagLint.Core.ThreadEnd in '..\..\core\DRagLint.Core.ThreadEnd.pas';

{$R 'dl-console-app.res'}

begin
  var Spec: TDLCmdSpec;
  Spec.Tool := 'dl-console';
  Spec.ValueSwitches := CONSOLE_VALUE_SWITCHES;
  Spec.FlagSwitches := CONSOLE_FLAG_SWITCHES;
  Spec.Help := 'Usage: dl-console [--project <App.dproj>] [--engine <drag-lint.exe>] [--show "<command>"]' + sLineBreak +
    'A window for every drag-lint command.' + sLineBreak +
    '  --state <file>    where the window keeps its history' + sLineBreak +
    '  --save-to <file>  the file "Save" writes without asking' + sLineBreak +
    '  --open-with <cmd> editor for a double-clicked row, e.g. "code -g {file}:{line}"' + sLineBreak +
    '  --view-host <exe> the chart viewer' + sLineBreak +
    '  --file <unit>     start at a place of another editor, with --word <name> or --line <n> [--column <n>].' + sLineBreak +
    '                    In Delphi 5 to 7, Tools > Configure Tools, Parameters (no quotes): ' + TOOLS_MENU_PARAMETERS + sLineBreak +
    '  --format-method   with --file and --line: show the method there before and after formatting; Apply writes it.' + sLineBreak +
    '                    Parameters in Delphi 5 to 7: ' + TOOLS_MENU_FORMAT_PARAMETERS;
  var Code: Integer;
  var Text: string;
  if EvaluateCmdLine(Spec, Copy(StartParams, 1), Text, Code) then { StartParams: repaired, so a cut path is no unknown switch }
  begin
    ShowCmdText(Spec.Tool, Text, Code <> DL_CMD_EXIT_OK);
    ExitCode := Code;
    Exit;
  end;
  if HandOverToOpenWindow then
    Exit; { the open window shows it }
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  TDLTheme.Init; { EXETHEME25: app mode / --theme style and UI font before the first form }
  Application.Title := 'DL Console';
  TDLErrorReport.Install;
  Application.CreateForm(TDLConsoleForm, DLConsoleForm);
  Application.Run;
end.
