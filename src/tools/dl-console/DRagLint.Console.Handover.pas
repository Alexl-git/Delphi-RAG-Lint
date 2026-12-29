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
  /// <summary>The Parameters line of Tools > Configure Tools. Tried in Delphi 5 on 2026-12-28. No quotes: Delphi 5 does not replace a
  /// macro that stands in them.</summary>
  TOOLS_MENU_PARAMETERS = '--file $EDNAME --line $ROW --column $COL';
  /// <summary>The Parameters line that shows the method at the cursor before and after formatting. $SAVE writes the file of the editor to
  /// disk first: the console reads the disk.</summary>
  TOOLS_MENU_FORMAT_PARAMETERS = '$SAVE --format-method ' + TOOLS_MENU_PARAMETERS;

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
    /// <summary>Whether the method at the place is shown before and after formatting.</summary>
    Format: Boolean;
    /// <summary>A drag-lint command to show; '' = none.</summary>
    Show: string;
    /// <summary>The whole command line as it arrived, when its --file names no existing file; '' else.</summary>
    Received: string;
    /// <summary>What the IDE did not send, for the bottom line: a macro it left as it was, or no word where only the word names the
    /// place; '' = nothing is missing.</summary>
    Notice: string;
    /// <summary>Whether there is anything to show. A project alone is no request: a plain start opens a window of its own.</summary>
    /// <returns>True with a file or a command.</returns>
    function Any: Boolean;
  end;

/// <summary>Reads the request out of a command line.</summary>
/// <param name="pParams">The parameters without the program name.</param>
/// <returns>The request. --file with a relative path is taken from the current folder. A --word that is no identifier (an old IDE
/// passes whatever stands at the cursor) is dropped. Quotes and blanks around a file, a word and a number do not count; a line or column
/// that is a macro ($ROW) is 0.</returns>
function RequestFrom(const pParams: TArray<string>): TDLRequest;

/// <summary>The request of a raw command line.</summary>
/// <param name="pLine">The line with the program name.</param>
/// <returns>As RequestFrom, with Received filled when the file is not there, and Notice when the IDE left something out.</returns>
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
  SWITCH_FORMAT = '--format-method';
  { only in the message between two consoles; the command line gate refuses them }
  SWITCH_RECEIVED = '--received';
  SWITCH_NOTICE = '--notice';
  MACRO_SIGN = '$';
  QUOTE = '"';
  QUOTE_1 = '''';
  { the switches an IDE fills with a macro, and what each of them carries }
  MACRO_SWITCHES: array[0..3] of string = (SWITCH_FILE, SWITCH_WORD, SWITCH_LINE, SWITCH_COLUMN);
  MACRO_THINGS: array[0..3] of string = ('no file', 'no word', 'no line', 'no column');
  NOTICE_MACRO = 'The IDE sent %s (macro not replaced: %s)';
  ADVICE_QUOTED = 'remove the quotes';
  ADVICE_UNKNOWN = 'this IDE does not know %s, see its list of macros';
  NOTICE_NO_WORD = 'The IDE sent no word (no name at the cursor, or the macro was not replaced: remove the quotes)';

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

{ The value without the quotes and blanks an IDE may leave around it. }
function Bare(const pValue: string): string;
begin
  Result := Trim(pValue.Replace(QUOTE, ''));
  if (Length(Result) > 1) and Result.StartsWith(QUOTE_1) and Result.EndsWith(QUOTE_1) then
    Result := Trim(Copy(Result, 2, Length(Result) - 2));
end;

function IsMacro(const pValue: string): Boolean;
begin
  Result := pValue.StartsWith(MACRO_SIGN) and not FileExists(pValue);
end;

{ '$C' would be a number for StrToInt }
function NumberIn(const pValue: string): Integer;
begin
  Result := if IsMacro(Bare(pValue)) then 0 else StrToIntDef(Bare(pValue), 0);
end;

function RequestFrom(const pParams: TArray<string>): TDLRequest;
var
  I: Integer;
  Value: string;
begin
  Result := Default(TDLRequest);
  Result.Format := MatchText(SWITCH_FORMAT, pParams);
  for I := 1 to High(pParams) do
  begin
    Value := pParams[I];
    if SameText(pParams[I - 1], SWITCH_PROJECT) then
      Result.Project := FullPath(Bare(Value))
    else if SameText(pParams[I - 1], SWITCH_FILE) then
      Result.FileName := FullPath(Bare(Value))
    else if SameText(pParams[I - 1], SWITCH_LINE) then
      Result.Line := NumberIn(Value)
    else if SameText(pParams[I - 1], SWITCH_COLUMN) then
      Result.Column := NumberIn(Value)
    else if SameText(pParams[I - 1], SWITCH_WORD) and IsName(Bare(Value)) then
      Result.Word := Bare(Value)
    else if SameText(pParams[I - 1], SWITCH_NOTICE) then
      Result.Notice := Value
    else if SameText(pParams[I - 1], SWITCH_SHOW) then
      Result.Show := Value
    else if SameText(pParams[I - 1], SWITCH_RECEIVED) then
      Result.Received := Value;
  end;
end;

{ What the IDE left out, read from the line as it came: ParamsOf has dropped the empty switches already. }
function NoticeOf(const pLine: string; const pRequest: TDLRequest): string;
begin
  Result := '';
  var Params: TArray<string> := SplitArgs(pLine);
  var Things: TArray<string> := nil;
  var Advice: string := '';
  for var I: Integer := 0 to High(MACRO_SWITCHES) do
  begin
    var At: Integer := IndexText(MACRO_SWITCHES[I], Params);
    if (At < 0) or (At = High(Params)) or not IsMacro(Bare(Params[At + 1])) then
      Continue;
    Things := Things + [MACRO_THINGS[I]];
    if Advice = '' then
      Advice := if pLine.Contains(QUOTE + Bare(Params[At + 1])) then ADVICE_QUOTED else Format(ADVICE_UNKNOWN, [Bare(Params[At + 1])]);
  end;
  if Things <> nil then
    Result := Format(NOTICE_MACRO, [string.Join(', ', Things), Advice])
  else if (pRequest.Word = '') and (pRequest.Line = 0) and MatchText(SWITCH_WORD, Params) then
    Result := NOTICE_NO_WORD;
end;

function RequestOfLine(const pLine: string): TDLRequest;
begin
  Result := RequestFrom(ParamsOf(pLine));
  Result.Notice := NoticeOf(pLine, Result);
  Result.Received := if (Result.FileName <> '') and not FileExists(Result.FileName) then pLine else '';
end;

function UnreadableFileLines(const pRequest: TDLRequest): TArray<string>;
begin
  Result := ['file not found: ' + pRequest.FileName, 'received: ' + pRequest.Received,
    'Parameters in Tools > Configure Tools: ' + TOOLS_MENU_PARAMETERS];
end;

function PackRequest(const pRequest: TDLRequest): string;
begin
  Result := if pRequest.Format then #0 + SWITCH_FORMAT else '';
  Result := string.Join(#0, [SWITCH_PROJECT, pRequest.Project, SWITCH_FILE, pRequest.FileName, SWITCH_LINE, pRequest.Line.ToString,
    SWITCH_COLUMN, pRequest.Column.ToString, SWITCH_WORD, pRequest.Word, SWITCH_SHOW, pRequest.Show,
    SWITCH_RECEIVED, pRequest.Received, SWITCH_NOTICE, pRequest.Notice]) + Result;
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
