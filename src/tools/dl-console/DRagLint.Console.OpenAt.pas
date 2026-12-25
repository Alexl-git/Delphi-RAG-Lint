unit DRagLint.Console.OpenAt;

/// <summary>Opens a file at a line in the user's editor when a row of the DL Console result list is double-clicked (slice S4-D).</summary>
/// <remarks>No VCL. The editor is a command line with placeholders (EditorCommandLine), chosen on the Settings page or with the switch
/// --open-with, for example <c>--open-with "code -g {file}:{line}"</c>); without one the shell's open verb opens the file (no line). After
/// SetOpenLog the pair is appended to that file as <c>file:line</c> instead and nothing starts (the GUI tests use it).</remarks>

interface

/// <summary>Opens a file at a line.</summary>
/// <param name="pFile">Full path of the file.</param>
/// <param name="pLine">1-based line; 0 when unknown.</param>
procedure OpenAt(const pFile: string; pLine: Integer);

/// <summary>Opens a page the engine wrote (.html) in the default browser, whatever editor --open-with names.</summary>
/// <param name="pFile">Full path of the page. After SetOpenLog it is appended there as <c>file:0</c> and nothing starts.</param>
procedure OpenPage(const pFile: string);

/// <summary>Writes down what the chart viewer does, for a GUI test that has to say why a chart is missing.</summary>
/// <param name="pText">The event.</param>
/// <remarks>Appended with the time to the file of SetOpenLog plus <c>.view</c>; without such a file nothing is written.</remarks>
procedure LogView(const pText: string);

/// <summary>Redirects OpenAt and OpenPage into a file, or back to the editor and the browser.</summary>
/// <param name="pFile">The log file; '' = start the editor again.</param>
procedure SetOpenLog(const pFile: string);

/// <summary>Sets the editor command line.</summary>
/// <param name="pCommand">Command line with {file} and {line}; '' = the shell's open verb.</param>
procedure SetOpenCommand(const pCommand: string);

/// <summary>Fills the placeholders of an editor command line.</summary>
/// <param name="pCommand">The command line with <c>{file}</c>, <c>{line}</c> or <c>{fileurl}</c> (the file percent-encoded, for a
/// draglint:// link), in any case.</param>
/// <param name="pFile">Full path of the file.</param>
/// <param name="pLine">1-based line.</param>
/// <returns>The line to start.</returns>
function EditorCommandLine(const pCommand, pFile: string; pLine: Integer): string;  // dl:ok unused-public-symbol@35e2 -- REVIEWED 2026-12-25 CONSOLE27: called by the tests, which this index does not hold

implementation

uses
  System.IOUtils,
  System.NetEncoding,
  System.SysUtils,
  Winapi.ShellAPI,
  Winapi.Windows,
  DragLint.Plugin.ChartView;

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

function EditorCommandLine(const pCommand, pFile: string; pLine: Integer): string;
var
  Url: string;
begin
  Url := TNetEncoding.URL.Encode(pFile).Replace('+', '%20');  { a real plus is %2B by now }
  Result := pCommand.Replace('{fileurl}', Url, [rfReplaceAll, rfIgnoreCase]).Replace('{line}', pLine.ToString, [rfReplaceAll, rfIgnoreCase])
    .Replace('{file}', pFile, [rfReplaceAll, rfIgnoreCase]);
end;

procedure LogView(const pText: string);
begin
  if GOpenLog <> '' then
    TFile.AppendAllText(GOpenLog + '.view', FormatDateTime('hh:nn:ss.zzz ', Now) + pText + sLineBreak);
end;

procedure OpenPage(const pFile: string);
begin
  if GOpenLog <> '' then
    TFile.AppendAllText(GOpenLog, pFile + ':0' + sLineBreak)
  else
    OpenPageInBrowser(pFile);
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
    Cmd := EditorCommandLine(GOpenCommand, pFile, pLine);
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