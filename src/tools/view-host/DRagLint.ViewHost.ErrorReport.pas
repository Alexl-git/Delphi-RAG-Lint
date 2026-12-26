unit DRagLint.ViewHost.ErrorReport;

/// <summary>Error reports of the chart viewer host: every exception drag-lint-view.exe does not handle itself is
/// written, with its call stack (unit, routine and line), to a bug report file by EurekaLog (lane v230 ELCOND23).</summary>
/// <remarks>The report goes to <c>%LOCALAPPDATA%\drag-lint\logs\drag-lint-view-&lt;yyyymmdd&gt;.el</c> (one file per
/// day; EurekaLog appends every report of that day) and EurekaLog's detailed dialog is shown (no send button, nothing
/// leaves the machine). EurekaLog is optional: without the DL_EUREKALOG define (msbuild property / environment
/// variable DL_EUREKALOG=1, set by build\build_view_host.bat when ecc32 is installed) <see cref="TViewHostErrorReport.Install"/>
/// does nothing and VCL shows its own box. The EurekaLog OPTIONS live in drag-lint-view.eof and are injected by ecc32
/// after msbuild: an exe built WITH the define by msbuild alone carries EurekaLog's code without its options and does
/// not start. The frozen command line is unchanged (no extra switch).</remarks>

interface

type
  /// <summary>Sets up the viewer host's error reports; call once from the main thread, before the form is created.</summary>
  TViewHostErrorReport = class
  public
    /// <summary>Points EurekaLog's report file at <see cref="LogFile"/> and turns its detailed dialog on; a no-op in a
    /// build without DL_EUREKALOG.</summary>
    /// <remarks>Not thread-safe; call from the main thread at start-up.</remarks>
    class procedure Install; static;
    /// <summary>The folder the report goes to: <c>%LOCALAPPDATA%\drag-lint\logs</c>.</summary>
    /// <returns>The folder, without a trailing backslash; it is created on the first report.</returns>
    class function LogDir: string; static;
    /// <summary>The report file of today: <c>&lt;LogDir&gt;\drag-lint-view-&lt;yyyymmdd&gt;.el</c>.</summary>
    /// <returns>The full path.</returns>
    class function LogFile: string; static;
  end;

implementation

uses
  {$IFDEF DL_EUREKALOG}
  ETypes,
  EException,
  EModules,
  EEvents,
  DRagLint.Core.DirWalk,
  {$ENDIF DL_EUREKALOG}
  System.SysUtils;

const
  LOG_SUBDIR = 'drag-lint\logs';
  LOG_PREFIX = 'drag-lint-view-';
  LOG_EXT = '.el';
  LOG_DATE = 'yyyymmdd';

class function TViewHostErrorReport.LogDir: string;
begin
  Result := IncludeTrailingPathDelimiter(GetEnvironmentVariable('LOCALAPPDATA')) + LOG_SUBDIR;
end;

class function TViewHostErrorReport.LogFile: string;
begin
  Result := IncludeTrailingPathDelimiter(LogDir) + LOG_PREFIX + FormatDateTime(LOG_DATE, Date) + LOG_EXT;
end;

{$IFDEF DL_EUREKALOG}
procedure ReportFileName(const pCustom: Pointer; pInfo: TEurekaExceptionInfo; const pFileType: TEurekaLogFileType;
  var pFileName: string; var pCallNext: Boolean);
begin
  { a folder that cannot be made keeps EurekaLog's own name, so the report is still written somewhere }
  if (pFileType = ftSavedBugReport) and TryCreateFolder(TViewHostErrorReport.LogDir) then
    pFileName := TViewHostErrorReport.LogFile;
end;
{$ENDIF DL_EUREKALOG}

class procedure TViewHostErrorReport.Install;
begin
  {$IFDEF DL_EUREKALOG}
  CurrentEurekaLogOptions.SaveLogFile := True;
  CurrentEurekaLogOptions.OutputPath := LogDir;
  RegisterEventCustomFileName(nil, ReportFileName);
  CurrentEurekaLogOptions.ExceptionDialogType := edtEurekaLogDetailed;
  {$ENDIF DL_EUREKALOG}
end;

end.
