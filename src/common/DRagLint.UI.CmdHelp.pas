unit DRagLint.UI.CmdHelp;

/// <summary>--help, --version and unknown switches for the shipped tools that open a window.</summary>
/// <remarks>One rule for all of them: help and version are answered with exit code 0 and no window, an unknown switch
/// (or a switch without its value) with the reason, the help and exit code 2. The text goes to the redirected output
/// or to the console the tool was started from; with neither it is a message box. No VCL, so the link handler can use
/// it too.</remarks>

interface

const
  /// <summary>Exit code of --help and --version.</summary>
  DL_CMD_EXIT_OK = 0;
  /// <summary>Exit code of an unknown switch and of a switch without its value.</summary>
  DL_CMD_EXIT_USAGE = 2;
  /// <summary>Environment variable: '1' shows the text as a message box even when an output is there (test seam).</summary>
  DL_ENV_CMDHELP_BOX = 'DRAGLINT_CMDHELP_BOX';

type
  /// <summary>What one tool accepts on its command line.</summary>
  /// <remarks>A value type. The theme switches --theme, --ui-font and --code-font (also as NAME=VALUE), the help and the
  /// version switches are always accepted and are not listed here.</remarks>
  TDLCmdSpec = record
    /// <summary>Program name, shown first in the help and as the title of the box.</summary>
    Tool: string;
    /// <summary>The lines after the name and version, starting with 'Usage:'.</summary>
    Help: string;
    /// <summary>Switches followed by a value in the next argument.</summary>
    ValueSwitches: TArray<string>;
    /// <summary>Switches without a value.</summary>
    FlagSwitches: TArray<string>;
  end;

/// <summary>Decides what a command line asks for. No output, no window.</summary>
/// <param name="pSpec">What the tool accepts.</param>
/// <param name="pArgs">The arguments without the program name.</param>
/// <param name="pText">The text to show; '' when the result is False.</param>
/// <param name="pExitCode">DL_CMD_EXIT_OK or DL_CMD_EXIT_USAGE; 0 when the result is False.</param>
/// <returns>False = the tool runs as usual. True = show pText and exit with pExitCode: a help switch anywhere, else an
/// unknown switch or a missing value, else --version. The value of a switch is never read as a switch.</returns>
/// <remarks>A switch starts with '-' or '/'; an argument with '/' that names an existing file is a file. Every other
/// argument is left to the tool.</remarks>
function EvaluateCmdLine(const pSpec: TDLCmdSpec; const pArgs: TArray<string>; out pText: string;
  out pExitCode: Integer): Boolean;

/// <summary>Shows a text of a tool: on the redirected output or the console, else in a message box.</summary>
/// <param name="pTool">Title of the box.</param>
/// <param name="pText">7-bit ASCII text.</param>
/// <param name="pIsError">True = stderr and an error icon.</param>
procedure ShowCmdText(const pTool, pText: string; pIsError: Boolean);

/// <summary>EvaluateCmdLine on the process command line, with the text shown.</summary>
/// <param name="pSpec">What the tool accepts.</param>
/// <param name="pExitCode">The exit code when the result is True.</param>
/// <returns>True = the line is answered; the caller exits with pExitCode and opens no window.</returns>
function HandleCmdLine(const pSpec: TDLCmdSpec; out pExitCode: Integer): Boolean;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.StrUtils,
  DRagLint.Core.Model; // DRAGLINT_VERSION is what --version prints

const
  HELP_SWITCHES: array[0..5] of string = ('--help', '-h', '/?', '-?', '/h', '/help');
  VERSION_SWITCHES: array[0..2] of string = ('--version', '-version', '/version');
  THEME_SWITCHES: array[0..2] of string = ('--theme', '--ui-font', '--code-font');
  COMMON_HELP = '  --theme light|dark, --ui-font "NAME,SIZE", --code-font "NAME,SIZE"' + sLineBreak +
    '  --help (-h, /?)   this text' + sLineBreak + '  --version         the version';

function ConsoleProcessList(pList: PDWORD; pCount: DWORD): DWORD; stdcall; external kernel32 name 'GetConsoleProcessList';

function LooksLikeSwitch(const pArg: string): Boolean;
begin
  Result := pArg.StartsWith('-') or (pArg.StartsWith('/') and not FileExists(pArg));
end;

{ --theme=dark: a theme switch with its value in the same argument }
function IsThemeAssignment(const pArg: string): Boolean;
begin
  var At := pArg.IndexOf('=');
  Result := (At > 0) and MatchText(Copy(pArg, 1, At), THEME_SWITCHES);
end;

function EvaluateCmdLine(const pSpec: TDLCmdSpec; const pArgs: TArray<string>; out pText: string;
  out pExitCode: Integer): Boolean;
var
  AskHelp, AskVersion: Boolean;
  Wrong: string;
begin
  pText := '';
  pExitCode := DL_CMD_EXIT_OK;
  AskHelp := False;
  AskVersion := False;
  Wrong := '';
  var I := 0;
  while I < Length(pArgs) do
  begin
    var Arg := pArgs[I];
    var Problem := '';
    if MatchText(Arg, HELP_SWITCHES) then
      AskHelp := True
    else if MatchText(Arg, VERSION_SWITCHES) then
      AskVersion := True
    else if MatchText(Arg, pSpec.ValueSwitches) or MatchText(Arg, THEME_SWITCHES) then
    begin
      Inc(I);
      if I >= Length(pArgs) then
        Problem := Arg + ' needs a value';
    end
    else if LooksLikeSwitch(Arg) and not MatchText(Arg, pSpec.FlagSwitches) and not IsThemeAssignment(Arg) then
      Problem := 'unknown switch: ' + Arg;
    if Wrong = '' then
      Wrong := Problem;
    Inc(I);
  end;
  var Head := pSpec.Tool + ' ' + DRAGLINT_VERSION;
  var Full := Head + sLineBreak + sLineBreak + pSpec.Help + sLineBreak + COMMON_HELP;
  if AskHelp then
    pText := Full
  else if Wrong <> '' then
  begin
    pText := pSpec.Tool + ': ' + Wrong + sLineBreak + sLineBreak + Full;
    pExitCode := DL_CMD_EXIT_USAGE;
  end
  else if AskVersion then
    pText := Head;
  Result := pText <> '';
end;

{ False when the handle is not there (a GUI program started without redirection) }
function WriteTo(pHandle: THandle; const pText: string): Boolean;
var
  Written: DWORD;
begin
  if (pHandle = 0) or (pHandle = INVALID_HANDLE_VALUE) then
    Exit(False);
  var Bytes := TEncoding.ASCII.GetBytes(pText + sLineBreak);
  Result := WriteFile(pHandle, Bytes[0], Length(Bytes), Written, nil);
end;

{ A console program started from Explorer has a console of its own, which closes with it }
function OwnsItsConsole(pHandle: THandle): Boolean;
var
  Ids: array[0..1] of DWORD;
begin
  Result := IsConsole and (GetFileType(pHandle) = FILE_TYPE_CHAR) and (ConsoleProcessList(@Ids[0], Length(Ids)) = 1);
end;

function WriteParentConsole(const pText: string): Boolean;
begin
  if IsConsole or not AttachConsole(ATTACH_PARENT_PROCESS) then
    Exit(False);
  var Con := CreateFile('CONOUT$', GENERIC_WRITE, FILE_SHARE_WRITE, nil, OPEN_EXISTING, 0, 0);
  if Con = INVALID_HANDLE_VALUE then
    Exit(False);
  try
    Result := WriteTo(Con, sLineBreak + pText);
  finally
    CloseHandle(Con);
  end;
end;

procedure ShowCmdText(const pTool, pText: string; pIsError: Boolean);
const
  STREAM: array[Boolean] of DWORD = (STD_OUTPUT_HANDLE, STD_ERROR_HANDLE);
  ICON: array[Boolean] of UINT = (MB_ICONINFORMATION, MB_ICONERROR);
begin
  if GetEnvironmentVariable(DL_ENV_CMDHELP_BOX) <> '1' then
  begin
    var H := GetStdHandle(STREAM[pIsError]);
    if not OwnsItsConsole(H) and WriteTo(H, pText) then
      Exit;
    if WriteParentConsole(pText) then
      Exit;
  end;
  MessageBox(0, PChar(pText), PChar(pTool), MB_OK or ICON[pIsError]);
end;

function HandleCmdLine(const pSpec: TDLCmdSpec; out pExitCode: Integer): Boolean;
var
  Args: TArray<string>;
  Text: string;
begin
  SetLength(Args, ParamCount);
  for var I := 1 to ParamCount do
    Args[I - 1] := ParamStr(I);
  Result := EvaluateCmdLine(pSpec, Args, Text, pExitCode);
  if Result then
    ShowCmdText(pSpec.Tool, Text, pExitCode <> DL_CMD_EXIT_OK);
end;

end.
