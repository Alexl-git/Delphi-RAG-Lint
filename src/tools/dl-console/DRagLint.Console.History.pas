unit DRagLint.Console.History;

/// <summary>What the DL Console remembers between runs: the last commands per project (most recent first, 20 each),
/// the last project, and a saved copy of an output.</summary>
/// <remarks>Pure functions over JSON text and files: no VCL. The state is one small document, {"last":"<project>",
/// "projects":{"<project>":["<command>", ...]}}; an unreadable document counts as empty, so a damaged file never
/// stops the window. Slice S2-E: the project bar and the run panel call these. A "recent" list (newest
/// first, MAX_RECENT) sits beside "last".</remarks>

interface

uses
  System.SysUtils;

const
  /// <summary>Commands kept per project.</summary>
  MAX_HISTORY = 20;

  /// <summary>Projects kept in the recent list.</summary>
  MAX_RECENT = 20;

type
  /// <summary>The state file holds something else than a state.</summary>
  EDLHistoryDamaged = class(Exception);

/// <summary>Where the console keeps its state.</summary>
/// <returns>%LOCALAPPDATA%\DragLint\console-history.json.</returns>
function HistoryFile: string;

/// <summary>Reads the state file.</summary>
/// <param name="pFile">The file.</param>
/// <returns>Its text; '' when it is missing.</returns>
/// <exception cref="ESettingsUnreadable">Another program holds the file.</exception>
/// <exception cref="EDLHistoryDamaged">It is not empty and holds no JSON object.</exception>
/// <remarks>After an exception the caller must not write the file: it does not know what is in it.</remarks>
function LoadHistory(const pFile: string): string;

/// <summary>Writes the state file, creating its folder.</summary>
/// <param name="pFile">The file.</param>
/// <param name="pJson">The document from AddCommand or SetLastProject.</param>
procedure SaveHistory(const pFile, pJson: string);

/// <summary>Puts a command first in a project's history.</summary>
/// <param name="pJson">The state so far; '' or damaged = empty.</param>
/// <param name="pProject">The project file the command ran for.</param>
/// <param name="pCommand">The command line.</param>
/// <returns>The new state: the command first, an earlier copy of it gone, at most MAX_HISTORY kept.</returns>
function AddCommand(const pJson, pProject, pCommand: string): string;

/// <summary>The commands of one project.</summary>
/// <param name="pJson">The state.</param>
/// <param name="pProject">The project file (case ignored).</param>
/// <returns>Most recent first; nil when there are none.</returns>
function CommandsOf(const pJson, pProject: string): TArray<string>;

/// <summary>Remembers the project the user chose last, and puts it first in the recent list.</summary>
/// <param name="pJson">The state so far.</param>
/// <param name="pProject">The project file.</param>
/// <returns>The new state: the project is the last one and first of the recent ones (an earlier copy, case ignored,
/// is gone; at most MAX_RECENT stay).</returns>
function SetLastProject(const pJson, pProject: string): string;

/// <summary>The project to open the window with.</summary>
/// <param name="pJson">The state.</param>
/// <returns>The last project; '' when none.</returns>
function LastProject(const pJson: string): string;

/// <summary>The projects the user opened, newest first.</summary>
/// <param name="pJson">The state.</param>
/// <returns>At most MAX_RECENT project files; nil when there are none.</returns>
function RecentProjects(const pJson: string): TArray<string>;

/// <summary>Saves an output as text.</summary>
/// <param name="pFile">The target file; an existing file is replaced.</param>
/// <param name="pText">The output as the window shows it.</param>
/// <summary>Whether the user said "Always run without asking" before a command that changes files.</summary>
/// <param name="pJson">The state.</param>
/// <returns>True only when the state holds a JSON true for it; nothing, damage or any other value asks.</returns>
function AlwaysRunWrites(const pJson: string): Boolean;

/// <summary>Remembers, or revokes, the permanent yes to a command that changes files.</summary>
/// <param name="pJson">The state so far.</param>
/// <param name="pOn">True = never ask again; False = ask again (the revoke).</param>
/// <returns>The new state; every other entry is kept.</returns>
function SetAlwaysRunWrites(const pJson: string; pOn: Boolean): string;

procedure SaveOutput(const pFile, pText: string);

/// <summary>The editor command line chosen on the Settings page.</summary>
/// <param name="pJson">The state.</param>
/// <returns>'' = the program Windows opens the file with.</returns>
function EditorCommand(const pJson: string): string;

/// <summary>Remembers the editor command line.</summary>
/// <param name="pJson">The state so far.</param>
/// <param name="pCommand">The command line; '' = the Windows default.</param>
/// <returns>The new state; every other entry is kept.</returns>
function SetEditorCommand(const pJson, pCommand: string): string;

implementation

uses
  System.Generics.Collections,
  System.IOUtils,
  System.JSON,
  DRagLint.Core.DirWalk,
  DRagLint.Core.Encoding; { TSourceFile }

const
  KEY_LAST = 'last';
  KEY_PROJECTS = 'projects';
  KEY_RECENT = 'recent';
  KEY_ALWAYS_WRITES = 'alwaysRunWrites';
  KEY_EDITOR = 'editor';

function HistoryFile: string;
begin
  Result := TPath.Combine(TPath.Combine(GetEnvironmentVariable('LOCALAPPDATA'), 'DragLint'), 'console-history.json');
end;

function LoadHistory(const pFile: string): string;
var
  LState: TJSONValue;
begin
  Result := '';
  if not TFile.Exists(pFile) then
    Exit;
  Result := TSourceFile.ReadSettings(pFile);
  LState := nil;
  if Trim(Result) <> '' then
  try
    LState := TJSONObject.ParseJSONValue(Result);  { nil for a syntax error }
    if LState is not TJSONObject then
      raise EDLHistoryDamaged.Create(pFile + ' is damaged. Delete it to start a new history.');
  finally
    LState.Free;
  end;
end;

procedure SaveHistory(const pFile, pJson: string);
begin
  CreateFolderIfMissing(TPath.GetDirectoryName(pFile));
  TFile.WriteAllText(pFile, pJson, TEncoding.UTF8);
end;

{ The state as an object the caller owns; a missing or damaged document gives an empty one. }
function StateOf(const pJson: string): TJSONObject;
var
  Value: TJSONValue;
begin
  Value := nil;
  if Trim(pJson) <> '' then
    try
      Value := TJSONObject.ParseJSONValue(pJson);
    except  // dl:ok bare-except@e412 -- REVIEWED 2026-12-18 CONSOLELINT: ParseJSONValue can raise on malformed text; a damaged history file must not crash the window, Value := nil gives an empty state
      Value := nil;  // a parser that raises is a bad file, not a crash of the window
    end;
  if Value is TJSONObject then
    Exit(TJSONObject(Value));
  Value.Free;
  Result := TJSONObject.Create;
end;

{ A member by its exact name. TryGetValue reads a name as a path (dots, brackets), so a file name needs this. }
function MemberOf(pObj: TJSONObject; const pName: string): TJSONValue;
var
  I: Integer;
begin
  for I := 0 to pObj.Count - 1 do
    if pObj.Pairs[I].JsonString.Value = pName then
      Exit(pObj.Pairs[I].JsonValue);
  Result := nil;
end;

{ The project's list inside the state, created when missing. }
function ListOf(pState: TJSONObject; const pProject: string): TJSONArray;
var
  Projects: TJSONObject;
  Key: string;
  Found: TJSONValue;
begin
  Key := LowerCase(pProject);
  Found := MemberOf(pState, KEY_PROJECTS);
  if Found is TJSONObject then
    Projects := TJSONObject(Found)
  else
  begin
    pState.RemovePair(KEY_PROJECTS).Free;
    Projects := TJSONObject.Create;
    pState.AddPair(KEY_PROJECTS, Projects);
  end;
  Found := MemberOf(Projects, Key);
  if Found is TJSONArray then
    Exit(TJSONArray(Found));
  Projects.RemovePair(Key).Free;
  Result := TJSONArray.Create;
  Projects.AddPair(Key, Result);
end;

function AddCommand(const pJson, pProject, pCommand: string): string;
var
  State: TJSONObject;
  List: TJSONArray;
  Old: TArray<string>;
  Line: string;
  Item: TJSONValue;
begin
  State := StateOf(pJson);
  try
    List := ListOf(State, pProject);
    for Item in List do
      Old := Old + [Item.Value];
    while List.Count > 0 do
      List.Remove(0).Free;
    List.Add(pCommand);
    for Line in Old do
      if (Line <> pCommand) and (List.Count < MAX_HISTORY) then
        List.Add(Line);
    Result := State.ToJSON;
  finally
    State.Free;
  end;
end;

function CommandsOf(const pJson, pProject: string): TArray<string>;
var
  State: TJSONObject;
  Found, Item: TJSONValue;
begin
  Result := nil;
  State := StateOf(pJson);
  try
    Found := MemberOf(State, KEY_PROJECTS);
    Found := if Found is TJSONObject then MemberOf(TJSONObject(Found), LowerCase(pProject)) else nil;
    if Found is TJSONArray then
      for Item in TJSONArray(Found) do
        Result := Result + [Item.Value];
  finally
    State.Free;
  end;
end;

function RecentProjects(const pJson: string): TArray<string>;
var
  State: TJSONObject;
  Found: TJSONValue;
  I: Integer;
begin
  Result := nil;
  State := StateOf(pJson);
  try
    Found := MemberOf(State, KEY_RECENT);
    if Found is TJSONArray then
      for I := 0 to TJSONArray(Found).Count - 1 do
        Result := Result + [TJSONArray(Found).Items[I].Value];
  finally
    State.Free;
  end;
end;

function SetLastProject(const pJson, pProject: string): string;
var
  State: TJSONObject;
  Recent: TJSONArray;
  Old: TArray<string>;
  Line: string;
begin
  Old := RecentProjects(pJson);
  State := StateOf(pJson);
  try
    State.RemovePair(KEY_LAST).Free;
    State.AddPair(KEY_LAST, pProject);
    State.RemovePair(KEY_RECENT).Free;
    Recent := TJSONArray.Create;
    State.AddPair(KEY_RECENT, Recent);
    Recent.Add(pProject);
    for Line in Old do
      if (not SameText(Line, pProject)) and (Recent.Count < MAX_RECENT) then
        Recent.Add(Line);
    Result := State.ToJSON;
  finally
    State.Free;
  end;
end;

function LastProject(const pJson: string): string;
var
  State: TJSONObject;
begin
  State := StateOf(pJson);
  try
    if not State.TryGetValue<string>(KEY_LAST, Result) then
      Result := '';
  finally
    State.Free;
  end;
end;

function AlwaysRunWrites(const pJson: string): Boolean;
var
  State: TJSONObject;
  Found: TJSONValue;
begin
  State := StateOf(pJson);
  try
    Found := MemberOf(State, KEY_ALWAYS_WRITES);
    Result := Found is TJSONTrue;
  finally
    State.Free;
  end;
end;

function SetAlwaysRunWrites(const pJson: string; pOn: Boolean): string;
var
  State: TJSONObject;
begin
  State := StateOf(pJson);
  try
    State.RemovePair(KEY_ALWAYS_WRITES).Free;
    State.AddPair(KEY_ALWAYS_WRITES, TJSONBool.Create(pOn));
    Result := State.ToJSON;
  finally
    State.Free;
  end;
end;

function EditorCommand(const pJson: string): string;
var
  State: TJSONObject;
begin
  State := StateOf(pJson);
  try
    if not State.TryGetValue<string>(KEY_EDITOR, Result) then
      Result := '';
  finally
    State.Free;
  end;
end;

function SetEditorCommand(const pJson, pCommand: string): string;
var
  State: TJSONObject;
begin
  State := StateOf(pJson);
  try
    State.RemovePair(KEY_EDITOR).Free;
    State.AddPair(KEY_EDITOR, pCommand);
    Result := State.ToJSON;
  finally
    State.Free;
  end;
end;

procedure SaveOutput(const pFile, pText: string);
begin
  CreateFolderIfMissing(TPath.GetDirectoryName(pFile));
  TFile.WriteAllText(pFile, pText, TEncoding.UTF8);
end;

end.
