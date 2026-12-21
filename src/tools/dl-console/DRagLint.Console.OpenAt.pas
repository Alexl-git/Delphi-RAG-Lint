unit DRagLint.Console.OpenAt;

/// <summary>Opens a file at a line in the user's editor when a row of the DL Console result list is double-clicked (slice S4-D).</summary>
/// <remarks>No VCL. The editor is a command line with the placeholders {file} and {line} (set with the switch --open-with, for
/// example <c>--open-with "code -g {file}:{line}"</c>); without one the shell's open verb opens the file (no line). After
/// SetOpenLog the pair is appended to that file as <c>file:line</c> instead and nothing starts (the GUI tests use it).</remarks>

interface

/// <summary>Opens a file at a line.</summary>
/// <param name="pFile">Full path of the file.</param>
/// <param name="pLine">1-based line; 0 when unknown.</param>
procedure OpenAt(const pFile: string; pLine: Integer);

/// <summary>Redirects OpenAt into a file, or back to the editor.</summary>
/// <param name="pFile">The log file; '' = start the editor again.</param>
procedure SetOpenLog(const pFile: string);

/// <summary>Sets the editor command line.</summary>
/// <param name="pCommand">Command line with {file} and {line}; '' = the shell's open verb.</param>
procedure SetOpenCommand(const pCommand: string);

implementation

uses
  System.IOUtils,
  System.SysUtils,
  Winapi.ShellAPI,
  Winapi.Windows;

var
  GOpenLog: string;
  GOpenCommand: string;

procedure SetOpenLog(const pFile: string);
begin
  GOpenLog := pFile;
end;

procedure SetOpenCommand(const pCommand: string);
begin
  GOpenCommand := pCommand;
end;

procedure OpenAt(const pFile: string; pLine: Integer);
var
  Cmd: string;
  Si: TStartupInfo;
  Pi: TProcessInformation;
begin
  if GOpenLog <> '' then
    TFile.AppendAllText(GOpenLog, pFile + ':' + pLine.ToString + sLineBreak)
  else if GOpenCommand = '' then
    ShellExecute(0, 'open', PChar(pFile), nil, nil, SW_SHOWNORMAL)
  else
  begin
    Cmd := GOpenCommand.Replace('{file}', pFile, [rfReplaceAll, rfIgnoreCase]).Replace('{line}', pLine.ToString, [rfReplaceAll, rfIgnoreCase]);
    UniqueString(Cmd);
    Si := Default(TStartupInfo);
    Si.cb := SizeOf(Si);
    if CreateProcess(nil, PChar(Cmd), nil, nil, False, 0, nil, nil, Si, Pi) then  // dl:ok unsafe-shellexecute@6f0d -- REVIEWED 2026-12-21 R21: the editor command line is the user's own setting (--open-with), the same trust as a shortcut
    begin
      CloseHandle(Pi.hThread);
      CloseHandle(Pi.hProcess);
    end;
  end;
end;

end.