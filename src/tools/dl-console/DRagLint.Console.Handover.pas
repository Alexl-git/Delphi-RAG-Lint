unit DRagLint.Console.Handover;

/// <summary>What another program asks the DL Console to show, and handing it to a window that is already open.</summary>
/// <remarks>The message between the two processes holds data only: a project, a place in a file, a command to show. Switches that
/// choose what the console starts (--engine, --open-with, --view-host, the state file) are not part of it, so an open window keeps
/// its own. The window that receives a command judges it itself (DRagLint.Console.Show.PlanShow).</remarks>

interface

uses
  Winapi.Windows;

const
  /// <summary>The dwData of the WM_COPYDATA message: 'DLC1'.</summary>
  HANDOVER_ID = $444C4331;
  /// <summary>The window property that marks an open DL Console.</summary>
  WINDOW_MARK = 'DragLint.Console.Window';
  /// <summary>The Parameters line of Tools > Configure Tools. Tried by the owner in Delphi 5: $EDNAME stands without quotes.</summary>
  TOOLS_MENU_PARAMETERS = '--file $EDNAME --word "$CURTOKEN"';

type
  /// <summary>One request.</summary>
  TDLRequest = record
    /// <summary>The project file; '' = the open one, or the one the file belongs to.</summary>
    Project: string;
    /// <summary>The file at the cursor; '' = none.</summary>
    FileName: string;
    /// <summary>1-based line; 0 = unknown.</summary>
    Line: Integer;
    /// <summary>1-based column; 0 = unknown.</summary>
    Column: Integer;
    /// <summary>The word at the cursor; '' = none.</summary>
    Word: string;
    /// <summary>A drag-lint command to show; '' = none.</summary>
    Show: string;
    /// <summary>The whole command line as it arrived, when its --file names no existing file; '' else.</summary>
    Received: string;
    /// <summary>Whether there is anything to show. A project alone is no request: a plain start opens a window of its own.</summary>
    /// <returns>True with a file or a command.</returns>
    function Any: Boolean;
  end;

/// <summary>Reads the request out of a command line.</summary>
/// <param name="pParams">The parameters without the program name.</param>
/// <returns>The request. --file with a relative path is taken from the current folder. A --word that is no identifier (an old IDE
/// passes whatever stands at the cursor) is dropped.</returns>
function RequestFrom(const pParams: TArray<string>): TDLRequest;

/// <summary>The request of a raw command line.</summary>
/// <param name="pLine">The line with the program name.</param>
/// <returns>As RequestFrom, with Received filled when the file is not there.</returns>
function RequestOfLine(const pLine: string): TDLRequest;

/// <summary>What the window says about a --file it cannot read.</summary>
/// <param name="pRequest">A request with Received.</param>
/// <returns>The file it looked for, the command line as it arrived, and the parameter line that works.</returns>
function UnreadableFileLines(const pRequest: TDLRequest): TArray<string>;

/// <summary>Packs a request for the message.</summary>
/// <param name="pRequest">The request.</param>
/// <returns>Its parameters, separated by #0.</returns>
function PackRequest(const pRequest: TDLRequest): string;  // dl:ok unused-public-symbol@13d3 -- REVIEWED 2026-12-25 CONSOLE27: called by the tests, which this index does not hold

/// <summary>Reads a message.</summary>
/// <param name="pData">The WM_COPYDATA structure.</param>
/// <param name="pRequest">The request.</param>
/// <returns>False for another message, an odd size, more than 64 KB, or a request that asks for nothing.</returns>
function UnpackRequest(const pData: TCopyDataStruct; out pRequest: TDLRequest): Boolean;

/// <summary>Marks a window as an open DL Console, so that a later start finds it.</summary>
/// <param name="pWindow">The main window.</param>
procedure MarkConsoleWindow(pWindow: HWND);

/// <summary>Takes the mark off again; call it while the window is being destroyed.</summary>
/// <param name="pWindow">The main window.</param>
/// <remarks>SetProp asks for this. Windows 11 was seen to clean up without it; older versions were not tried.</remarks>
procedure UnmarkConsoleWindow(pWindow: HWND);

/// <summary>Hands this start's request to a console window that is already open on this desktop.</summary>
/// <returns>True when a window took it: this process has nothing left to do. False without a request, with --new-window, or when no
/// window answers in time.</returns>
function HandOverToOpenWindow: Boolean;

implementation

uses
  System.IOUtils,
  System.StrUtils,
  System.SysUtils,
  Winapi.Messages,
  DRagLint.Console.Show,
  DRagLint.Core.EditorArgs;

const
  MAX_BYTES = 65536;
  SEND_TIMEOUT_MS = 5000;
  SWITCH_NEW_WINDOW = '--new-window';
  SWITCH_PROJECT = '--project';
  SWITCH_FILE = '--file';
  SWITCH_LINE = '--line';
  SWITCH_COLUMN = '--column';
  SWITCH_WORD = '--word';
  SWITCH_SHOW = '--show';
  { only in the message between two consoles; the command line gate refuses it }
  SWITCH_RECEIVED = '--received';

function TDLRequest.Any: Boolean;
begin
  Result := (FileName <> '') or (Show <> '');
end;

function IsName(const pText: string): Boolean;
var
  Part: string;
begin
  Result := pText <> '';
  for Part in pText.Split(['.']) do
    if not IsValidIdent(Part) then
      Exit(False);
end;

function FullPath(const pFile: string): string;
begin
  Result := pFile;
  if (pFile <> '') and TPath.HasValidPathChars(pFile, False) then
    Result := LongFileName(pFile);
end;

function RequestFrom(const pParams: TArray<string>): TDLRequest;
var
  I: Integer;
  Value: string;
begin
  Result := Default(TDLRequest);
  for I := 1 to High(pParams) do
  begin
    Value := pParams[I];
    if SameText(pParams[I - 1], SWITCH_PROJECT) then
      Result.Project := FullPath(Value)
    else if SameText(pParams[I - 1], SWITCH_FILE) then
      Result.FileName := FullPath(Value)
    else if SameText(pParams[I - 1], SWITCH_LINE) then
      Result.Line := StrToIntDef(Value, 0)
    else if SameText(pParams[I - 1], SWITCH_COLUMN) then
      Result.Column := StrToIntDef(Value, 0)
    else if SameText(pParams[I - 1], SWITCH_WORD) and IsName(Value) then
      Result.Word := Value
    else if SameText(pParams[I - 1], SWITCH_SHOW) then
      Result.Show := Value
    else if SameText(pParams[I - 1], SWITCH_RECEIVED) then
      Result.Received := Value;
  end;
end;

function RequestOfLine(const pLine: string): TDLRequest;
begin
  Result := RequestFrom(ParamsOf(pLine));
  Result.Received := if (Result.FileName <> '') and not FileExists(Result.FileName) then pLine else '';
end;

function UnreadableFileLines(const pRequest: TDLRequest): TArray<string>;
begin
  Result := ['file not found: ' + pRequest.FileName, 'received: ' + pRequest.Received,
    'Parameters in Tools > Configure Tools: ' + TOOLS_MENU_PARAMETERS];
end;

function PackRequest(const pRequest: TDLRequest): string;
begin
  Result := string.Join(#0, [SWITCH_PROJECT, pRequest.Project, SWITCH_FILE, pRequest.FileName, SWITCH_LINE, pRequest.Line.ToString,
    SWITCH_COLUMN, pRequest.Column.ToString, SWITCH_WORD, pRequest.Word, SWITCH_SHOW, pRequest.Show,
    SWITCH_RECEIVED, pRequest.Received]);
end;

function UnpackRequest(const pData: TCopyDataStruct; out pRequest: TDLRequest): Boolean;
var
  Text: string;
begin
  pRequest := Default(TDLRequest);
  Result := (pData.dwData = HANDOVER_ID) and (pData.lpData <> nil) and (pData.cbData > 0) and (pData.cbData <= MAX_BYTES)
    and (pData.cbData mod SizeOf(Char) = 0);
  if not Result then
    Exit;
  SetString(Text, PChar(pData.lpData), pData.cbData div SizeOf(Char));
  pRequest := RequestFrom(Text.Split([#0]));
  Result := pRequest.Any;
end;

procedure MarkConsoleWindow(pWindow: HWND);
begin
  SetProp(pWindow, WINDOW_MARK, 1);
end;

procedure UnmarkConsoleWindow(pWindow: HWND);
begin
  RemoveProp(pWindow, WINDOW_MARK);
end;

function FindMarked(pWindow: HWND; pFound: LPARAM): BOOL; stdcall;
begin
  Result := GetProp(pWindow, WINDOW_MARK) = 0;
  if not Result then
    PHandle(pFound)^ := pWindow;
end;

function HandOverToOpenWindow: Boolean;
var
  Params: TArray<string>;
  Request: TDLRequest;
  Window: HWND;
  Process: DWORD;
  Text: string;
  Data: TCopyDataStruct;
  Answer: DWORD_PTR;
begin
  Result := False;
  Params := StartParams;
  if MatchText(SWITCH_NEW_WINDOW, Params) then
    Exit;
  Request := RequestOfLine(string(GetCommandLine));
  Window := 0;
  if Request.Any then
    EnumWindows(@FindMarked, LPARAM(@Window));
  if Window = 0 then
    Exit;
  { this process was started by the user's click, so it may pass the foreground on }
  GetWindowThreadProcessId(Window, Process);
  AllowSetForegroundWindow(Process);
  Text := PackRequest(Request);
  Data.dwData := HANDOVER_ID;
  Data.cbData := Length(Text) * SizeOf(Char);
  Data.lpData := PChar(Text);
  Answer := 0;
  Result := (SendMessageTimeout(Window, WM_COPYDATA, 0, LPARAM(@Data), SMTO_ABORTIFHUNG, SEND_TIMEOUT_MS, @Answer) <> 0) and (Answer = 1);
end;

end.
