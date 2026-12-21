unit DRagLint.Console.ErrorReport;

/// <summary>Error reports of the DL Console: every exception the console does not handle itself is written, with its
/// call stack (unit, routine and line), to a bug report file by EurekaLog.</summary>
/// <remarks>The report goes to <c>%LOCALAPPDATA%\drag-lint\logs\dl-console-&lt;yyyymmdd&gt;.el</c> (one file per
/// day; EurekaLog appends every report of that day). <c>--error-log-dir &lt;dir&gt;</c> puts it in another folder.
/// A user run shows EurekaLog's detailed dialog (no send button, nothing leaves the machine); the options file itself has
/// no dialog, so an exception before <see cref="TDLErrorReport.Install"/> is logged silently. A test run
/// (<c>--test-names</c>) shows NO dialog: the report is written and the process ends with exit code
/// <see cref="EXIT_ERROR_LOGGED"/>, so a GUI test never leaves a box on the desktop.
/// <c>--test-raise</c> raises <see cref="EDLConsoleTestRaise"/> from the main thread's message loop once the window
/// is up: the proof that a report is written. Without the EUREKALOG define (a build without EurekaLog, e.g. Delphi
/// Community Edition) <see cref="TDLErrorReport.Install"/> only arms <c>--test-raise</c>; VCL shows its own box.
/// The EurekaLog OPTIONS live in dl-console.eof and are injected by ecc32 after msbuild
/// (build\build_dl_console.bat): an exe built by msbuild alone carries EurekaLog's code without its options and does not start.</remarks>

interface

uses
  System.SysUtils;

const
  /// <summary>Exit code of a test run (<c>--test-names</c>) that wrote a bug report and ended.</summary>
  EXIT_ERROR_LOGGED = 3;

type
  /// <summary>The deliberate exception of <c>--test-raise</c>.</summary>
  EDLConsoleTestRaise = class(Exception);

  /// <summary>Sets up the console's error reports; call once, before the main form is created.</summary>
  TDLErrorReport = class
  public
    /// <summary>Points EurekaLog's report file at the log folder, turns the dialog off for a test run, and arms
    /// <c>--test-raise</c>.</summary>
    /// <remarks>Reads the command line itself. Not thread-safe; call from the main thread at start-up.</remarks>
    class procedure Install; static;
    /// <summary>The folder the report goes to: <c>--error-log-dir</c>, else <c>%LOCALAPPDATA%\drag-lint\logs</c>.</summary>
    /// <returns>The folder, without a trailing backslash; it is created on the first report.</returns>
    class function LogDir: string; static;
    /// <summary>The report file of today: <c>&lt;LogDir&gt;\dl-console-&lt;yyyymmdd&gt;.el</c>.</summary>
    /// <returns>The full path.</returns>
    class function LogFile: string; static;
  end;

implementation

uses
  {$IFDEF EUREKALOG}
  Winapi.Windows,
  ETypes,
  EException,
  EModules,
  EEvents,
  {$ENDIF}
  System.Classes,
  Vcl.ExtCtrls,
  Vcl.Forms;

const
  { The whole argument, as the main form compares them (FindCmdLineSwitch strips only ONE leading dash) }
  SWITCH_LOG_DIR = '--error-log-dir';
  SWITCH_TEST_RAISE = '--test-raise';
  SWITCH_TEST_NAMES = '--test-names';
  LOG_PREFIX = 'dl-console-';
  LOG_EXT = '.el';
  LOG_DATE = 'yyyymmdd';
  TEST_RAISE_DELAY_MS = 500;
  TEST_RAISE_TEXT = 'dl-console --test-raise: deliberate exception for the error report test';

type
  { Owned by Application: freed with it }
  TDLTestRaiser = class(TComponent)
  public
    procedure TimerFired(pSender: TObject);
  end;

{ The index of pSwitch on the command line, 0 when it is not there }
function SwitchAt(const pSwitch: string): Integer;
var
  I: Integer;
begin
  for I := 1 to ParamCount do
    if SameText(ParamStr(I), pSwitch) then
      Exit(I);
  Result := 0;
end;

procedure TDLTestRaiser.TimerFired(pSender: TObject);
begin
  (pSender as TTimer).Enabled := False;
  raise EDLConsoleTestRaise.Create(TEST_RAISE_TEXT); { CELOG-RAISE: the test asserts this line is in the report }
end;

class function TDLErrorReport.LogDir: string;
var
  At: Integer;
begin
  At := SwitchAt(SWITCH_LOG_DIR);
  if (At > 0) and (At < ParamCount) and (ParamStr(At + 1) <> '') then
    Exit(ExcludeTrailingPathDelimiter(ExpandFileName(ParamStr(At + 1))));
  Result := IncludeTrailingPathDelimiter(GetEnvironmentVariable('LOCALAPPDATA')) + 'drag-lint\logs';
end;

class function TDLErrorReport.LogFile: string;
begin
  Result := IncludeTrailingPathDelimiter(LogDir) + LOG_PREFIX + FormatDateTime(LOG_DATE, Date) + LOG_EXT;
end;

{$IFDEF EUREKALOG}
procedure ReportFileName(const pCustom: Pointer; pInfo: TEurekaExceptionInfo; const pFileType: TEurekaLogFileType;
  var pFileName: string; var pCallNext: Boolean);
begin
  { a folder that cannot be made keeps EurekaLog's own name, so the report is still written somewhere }
  if (pFileType = ftSavedBugReport) and ForceDirectories(TDLErrorReport.LogDir) then
    pFileName := TDLErrorReport.LogFile;
end;

procedure EndTestRunAfterSave(const pCustom: Pointer; pInfo: TEurekaExceptionInfo; const pAction: TEurekaActionType;
  const pAdditional: string; var pExecute: Boolean; var pCallNext: Boolean);
begin
  { The report is on disk and closed: a test run ends here, no window is left behind }
  if pAction = atSavedLogFile then
    ExitProcess(EXIT_ERROR_LOGGED);  // dl:ok halt-in-library@71d2 -- REVIEWED 2026-12-21 CELOG: a --test-names run must end right after EurekaLog saved the report, from inside its exception processing; no caller exists to return to, and Halt would run finalization inside the handler
end;
{$ENDIF}

class procedure TDLErrorReport.Install;
var
  Raiser: TDLTestRaiser;
  Timer: TTimer;
begin
  {$IFDEF EUREKALOG}
  CurrentEurekaLogOptions.SaveLogFile := True;
  CurrentEurekaLogOptions.OutputPath := LogDir;
  RegisterEventCustomFileName(nil, ReportFileName);
  { dl-console.eof has NO dialog, so nothing raised before this line (or in a test run) can put a box on the desktop;
    only a user run gets the detailed dialog }
  if SwitchAt(SWITCH_TEST_NAMES) > 0 then
    RegisterEventExceptionAction(nil, EndTestRunAfterSave)
  else
    CurrentEurekaLogOptions.ExceptionDialogType := edtEurekaLogDetailed;
  {$ENDIF}
  if SwitchAt(SWITCH_TEST_RAISE) > 0 then
  begin
    Raiser := TDLTestRaiser.Create(Application);
    Timer := TTimer.Create(Raiser);  // dl:ok object-leak@cf12 -- REVIEWED 2026-12-21 CELOG: the timer is owned by Raiser, which Application owns; both are freed with Application
    Timer.Interval := TEST_RAISE_DELAY_MS;
    Timer.OnTimer := Raiser.TimerFired;
    Timer.Enabled := True;
  end;
end;

end.
