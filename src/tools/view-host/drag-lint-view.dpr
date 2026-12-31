program drag_lint_view;

{ drag-lint-view.exe -- the chart / site viewer host (PLAN-160 item 1): a Win64 VCL window with a TEdgeBrowser that
  the IDE plugin docks into its "drag-lint Chart" frame (lane CHARTFRAME). Owned by lane VIEWHOST. Command line
  (frozen, C:\TEMP\claude\lanes\v160\CONTRACTS.md section 2):
    drag-lint-view.exe --parent-hwnd <HWND> --parent-pid <PID> --bundle <file.html | folder>
      [--theme light|dark] [--ui-font "NAME,SIZE"] [--code-font "NAME,SIZE"]   (2.5 EXETHEME25, DRagLint.UI.Theme)
  Exit 0 = closed / parent gone, 2 = usage, 3 = WebView2 runtime or WebView2Loader.dll missing.
  WebView2Loader.dll (x64) must sit beside the exe: third_party\webview2\x64\WebView2Loader.dll.
  Error reports (EurekaLog, optional, v230 ELCOND23; DRagLint.ViewHost.ErrorReport): its units are in only when the msbuild
  property / environment variable DL_EUREKALOG is 1 -- build\build_view_host.bat sets it when ecc32 is installed and then
  injects drag-lint-view.eof with ecc32 --el_alter_exe (without that step such an exe does not start). }

uses
  DRagLint.Core.Model in '..\..\core\DRagLint.Core.Model.pas',
  DRagLint.UI.CmdHelp in '..\..\common\DRagLint.UI.CmdHelp.pas',
  DRagLint.Core.DirWalk in '..\..\core\DRagLint.Core.DirWalk.pas',
  DRagLint.Core.ThreadEnd in '..\..\core\DRagLint.Core.ThreadEnd.pas',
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
  DRagLint.ViewHost.ErrorReport in 'DRagLint.ViewHost.ErrorReport.pas',
  DRagLint.UI.Theme in '..\..\common\DRagLint.UI.Theme.pas',
  DRagLint.ViewHost.Args in 'DRagLint.ViewHost.Args.pas',
  DRagLint.ViewHost.Bridge in 'DRagLint.ViewHost.Bridge.pas',
  DRagLint.ViewHost.UserData in 'DRagLint.ViewHost.UserData.pas',
  DRagLint.ViewHost.Trace in 'DRagLint.ViewHost.Trace.pas',
  DRagLint.ViewHost.Form in 'DRagLint.ViewHost.Form.pas',
  DRagLint.ViewHost.Main in 'DRagLint.ViewHost.Main.pas';

{$R '..\..\common\DRagLint.UI.Dpi.res'}

begin
  ExitCode := RunViewHost;
end.