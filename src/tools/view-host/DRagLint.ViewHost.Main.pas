unit DRagLint.ViewHost.Main;

{ drag-lint 1.60 -- the viewer host program body (PLAN-160 item 1). Contract of the command line, the exit
  codes and the parent watch: C:\TEMP\claude\lanes\v160\CONTRACTS.md section 2; the parent channel:
  DRagLint.ViewHost.Bridge. }

interface

const
  /// <summary>Environment variable: '1' makes the host behave as if the WebView2 runtime were missing (exit
  /// 3, no window), so the plugin's no-runtime fallback can be tested on a machine that has the runtime.</summary>
  ENV_VIEW_NO_RUNTIME = 'DRAGLINT_VIEW_NO_RUNTIME';
  /// <summary>File name of the WebView2 loader; only the copy beside drag-lint-view.exe is used.</summary>
  WEBVIEW2_LOADER_DLL = 'WebView2Loader.dll';

/// <summary>Runs the viewer host from the process command line: parses it, checks the WebView2 runtime, then
/// shows the bundle docked into --parent-hwnd until the parent process or window is gone or the parent sends
/// close.</summary>
/// <returns>The process exit code: 0 = closed normally or parent gone (also when --parent-hwnd names no window
/// at start-up: the parent frame closed or was recreated before the host started; nothing is shown, v240 VIEWEL24); 2 = usage (unknown / repeated /
/// missing flag, bad number, bundle missing); 3 = WebView2Loader.dll not beside the exe, the WebView2
/// runtime not installed, or ENV_VIEW_NO_RUNTIME = '1'; 4 = the runtime is installed but the WebView did not start, the
/// parent got the reason as an 'error' event. On 2 and 3 no window is shown.</returns>
/// <remarks>GUI subsystem: writes nothing to stdout or stderr. The loader is never taken from PATH (spec
/// 3.3 rule 3): an explicit path beside the exe is loaded or nothing.</remarks>
function RunViewHost: Integer;

implementation

uses
  Winapi.Windows, Winapi.ActiveX, System.SysUtils, Vcl.Forms, Winapi.EdgeUtils,
  DRagLint.ViewHost.Args, // dl:unit DRagLint.ViewHost.Args accepted
  DRagLint.ViewHost.ErrorReport,
  DRagLint.ViewHost.Form,
  DRagLint.UI.Theme;

{ True when --parent-hwnd was given and names no window (any more): docking into it raises EOSError 1400
  "Invalid window handle" in VCL's CreateWnd (v240 VIEWEL24) }
function ParentGone(pParentHwnd: NativeUInt): Boolean;
begin
  Result := (pParentHwnd <> 0) and not IsWindow(HWND(pParentHwnd));
end;

{ False when ENV_VIEW_NO_RUNTIME is '1', the loader file is missing or does not load, or no runtime is installed }
function WebView2RuntimeUsable(const pLoaderPath: string): Boolean;
var
  Version: PWideChar;
begin
  if GetEnvironmentVariable(ENV_VIEW_NO_RUNTIME) = '1' then
    Exit(False);
  if not FileExists(pLoaderPath) then
    Exit(False);
  SetWebView2Path(pLoaderPath);
  if not CheckWebView2Loaded then
    Exit(False);
  Version := nil;
  Result := Succeeded(GetAvailableCoreWebView2BrowserVersionString(nil, Version)) and (Version <> nil) and
    (Version^ <> #0);
  if Version <> nil then
    CoTaskMemFree(Version);
end;

function RunViewHost: Integer;
var
  Parsed: TViewHostArgs;
  Why: string;
begin
  { EXETHEME25: --theme / --ui-font / --code-font are the shared theme switches, not view-host flags }
  if not ParseViewHostArgs(StripUiSwitches(CommandLineArgs), Parsed, Why) then
    Exit(VIEW_EXIT_USAGE);
  if ParentGone(Parsed.ParentHwnd) then
  begin
    Exit(VIEW_EXIT_OK);
  end;
  if not WebView2RuntimeUsable(ExtractFilePath(ParamStr(0)) + WEBVIEW2_LOADER_DLL) then
    Exit(VIEW_EXIT_NO_RUNTIME);
  TViewHostErrorReport.Install;
  Application.Initialize;
  TDLTheme.Init;
  Application.ShowMainForm := False;
  var Host: TViewHostForm;
  try
    Host := TViewHostForm.CreateHost(Parsed);
  except
    { the parent can still die between the check above and the dock }
    on EOSError do
    begin
      if not ParentGone(Parsed.ParentHwnd) then
      begin
        raise;
      end;
      Exit(VIEW_EXIT_OK);
    end;
  end;
  try
    while not Application.Terminated do
      Application.HandleMessage;
    Result := Host.HostExitCode;
  finally
    Host.Free;
  end;
end;

end.
