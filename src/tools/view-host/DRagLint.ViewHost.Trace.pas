unit DRagLint.ViewHost.Trace;

/// <summary>A time-stamped log of the viewer's start, for a chart that does not appear.</summary>
/// <remarks>Off unless the environment variable DRAGLINT_VIEW_TRACE names a file; the process id is added to its name.</remarks>

interface

const
  /// <summary>The environment variable that names the log file.</summary>
  ENV_VIEW_TRACE = 'DRAGLINT_VIEW_TRACE';
  /// <summary>For tests: while the file this variable names exists, the viewer starts but opens no page.</summary>
  ENV_VIEW_NO_PAGE = 'DRAGLINT_VIEW_NO_PAGE';

/// <summary>Writes one line: time, milliseconds since the process started, the text.</summary>
/// <param name="pText">The text.</param>
/// <remarks>Never raises: a log that cannot be written is no reason to show no chart.</remarks>
procedure Trace(const pText: string);

implementation

uses
  System.SysUtils,
  Winapi.Windows;

var
  GFile: string;
  GStart: UInt64;

procedure Trace(const pText: string);
var
  Log: TextFile;
begin
  if GFile = '' then
    Exit;
  {$I-}
  AssignFile(Log, GFile);
  if FileExists(GFile) then
    Append(Log)
  else
    Rewrite(Log);
  if IOResult = 0 then
  begin
    Writeln(Log, FormatDateTime('hh:nn:ss.zzz', Now), ' +', GetTickCount64 - GStart, ' ', pText);
    CloseFile(Log);
  end;
  if IOResult <> 0 then
    GFile := '';
  {$I+}
end;

initialization
  GStart := GetTickCount64;
  GFile := GetEnvironmentVariable(ENV_VIEW_TRACE);
  if GFile <> '' then
    GFile := GFile + '.' + GetCurrentProcessId.ToString;
end.