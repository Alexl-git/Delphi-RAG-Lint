program dl_console;

{ dl-console.exe -- the DL Console: a window for every drag-lint command, for users without the IDE plugin.
  Plain VCL (it builds in Delphi Community Edition) and it only SPAWNS drag-lint.exe.
    dl-console.exe [--project <x.dproj|x.dpr|x.dpk>] [--engine <drag-lint.exe>] [--test-names]
  --state <file> keeps the recent projects, the last project and the commands per project there (default:
  %LOCALAPPDATA%\DragLint\console-history.json; a --test-names run without --state keeps nothing).
  --save-to <file>, --commands <file>, --url-log <file>: for scripted tests (Save output without a dialog, a command list
  instead of the one beside the engine, addresses of the "?" buttons written to a file instead of opening a browser).
  --test-names marks every control with the window property 'dl:<name>' for the GUI tests; it also turns the EurekaLog
  error dialog off (the report is written, the process ends with exit code 3).
  Error reports (EurekaLog, DRagLint.Console.ErrorReport): %LOCALAPPDATA%\drag-lint\logs\dl-console-<yyyymmdd>.el, or the folder of
  --error-log-dir <dir>. --test-raise raises a deliberate exception once the window is up (the error report test).
  Built by build\build_dl_console.bat: msbuild, then ecc32 --el_alter_exe injects dl-console.eof; without that step the exe
  does not start.
  dl-console-app.res is checked in (manifest: themed controls, per-monitor DPI, and the version info = DRAGLINT_VERSION); it is\r\n  rewritten from dl-console-app.rc by build\make_console_res.ps1 on every build_dl_console.bat run.
  It is NOT called dl-console.res: msbuild writes a file of that name itself on every build. }

uses
  {$IFDEF EurekaLog}
  EMemLeaks,
  EResLeaks,
  EDebugExports,
  EFixSafeCallException,
  EMapWin32,
  EAppVCL,
  EDialogWinAPIEurekaLogDetailed,
  ExceptionLog7,
  {$ENDIF EurekaLog}
  Vcl.Forms,
  DRagLint.Core.ThreadJoin in '..\..\core\DRagLint.Core.ThreadJoin.pas',
  DRagLint.Core.OutputEncoding in '..\..\core\DRagLint.Core.OutputEncoding.pas',
  DRagLint.Core.ControlChannel in '..\..\core\DRagLint.Core.ControlChannel.pas',
  DRagLint.Core.EngineHold in '..\..\core\DRagLint.Core.EngineHold.pas',
  DragLint.Plugin.ProcRun in '..\..\delphi-plugin\DragLint.Plugin.ProcRun.pas',
  DragLint.Plugin.HelpIndex in '..\..\delphi-plugin\DragLint.Plugin.HelpIndex.pas',
  DRagLint.Console.ErrorReport in 'DRagLint.Console.ErrorReport.pas',
  DRagLint.Console.Model in 'DRagLint.Console.Model.pas',
  DRagLint.Console.Engine in 'DRagLint.Console.Engine.pas',
  DRagLint.Console.Runner in 'DRagLint.Console.Runner.pas',
  DRagLint.Console.Ui in 'DRagLint.Console.Ui.pas',
  DRagLint.Console.Catalog in 'DRagLint.Console.Catalog.pas',
  DRagLint.Console.Writes in 'DRagLint.Console.Writes.pas',
  DRagLint.Console.Confirm in 'DRagLint.Console.Confirm.pas',
  DRagLint.Console.History in 'DRagLint.Console.History.pas',
  DRagLint.Console.Help in 'DRagLint.Console.Help.pas',
  DRagLint.Console.ProjectBar in 'DRagLint.Console.ProjectBar.pas' {DLProjectBar: TFrame},
  DRagLint.Console.CommandList in 'DRagLint.Console.CommandList.pas' {DLCommandList: TFrame},
  DRagLint.Console.ParamForm in 'DRagLint.Console.ParamForm.pas' {DLParamForm: TFrame},
  DRagLint.Console.RunPanel in 'DRagLint.Console.RunPanel.pas' {DLRunPanel: TFrame},
  DRagLint.Console.MainForm in 'DRagLint.Console.MainForm.pas' {DLConsoleForm};

{$R 'dl-console-app.res'}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := 'DL Console';
  TDLErrorReport.Install;
  Application.CreateForm(TDLConsoleForm, DLConsoleForm);
  Application.Run;
end.
