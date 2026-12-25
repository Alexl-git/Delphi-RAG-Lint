unit DRagLint.ViewHost.UserData;

/// <summary>Gives every running drag-lint-view.exe a WebView2 user data folder of its own.</summary>
/// <remarks>WebView2 shares one browser process between all windows on the same folder. That process belongs to the viewer that started
/// it: it lives on that viewer's desktop and dies with that viewer's kill-on-close job. Another viewer on the folder (the IDE and the
/// DL Console, two IDEs) then failed to start with 0x800700AA (busy). The first viewer uses the plain folder, which stays; a viewer
/// beside it uses folder-2, folder-3 and so on, which it removes at its end. What a killed viewer left is removed by a later
/// start.</remarks>

interface

type
  /// <summary>A folder taken by this process.</summary>
  /// <remarks>Keep it as long as the WebView lives. The end of the process, also a kill, gives the folder free.</remarks>
  TUserDataSlot = class
  strict private
    FFolder: string;
    FLock: THandle;
    FExtra: Boolean;
  public
    /// <summary>Takes the first folder that no viewer and no browser process uses.</summary>
    /// <param name="pBase">The folder of the first viewer.</param>
    /// <remarks>When none can be taken (no right to write there) Folder is pBase and WebView2 reports the reason.</remarks>
    constructor Create(const pBase: string);
    /// <summary>Gives the folder free; an extra one (not pBase) is removed.</summary>
    /// <remarks>Call it after the WebView is gone. Waits up to 1.2 seconds for its browser process to end; when that takes longer, the
    /// folder stays for RemoveLeftovers of a later start.</remarks>
    destructor Destroy; override;
    /// <summary>Removes the extra folders that nobody uses any more.</summary>
    /// <param name="pBase">The folder of the first viewer; it is never removed.</param>
    class procedure RemoveLeftovers(const pBase: string); static;
    /// <summary>The folder for TEdgeBrowser.UserDataFolder.</summary>
    property Folder: string read FFolder;
  end;

const
  /// <summary>Environment variable with another base folder; the tests use it, so that they never meet the viewer of an open IDE.</summary>
  ENV_VIEW_USER_DATA = 'DRAGLINT_VIEW_USER_DATA';

/// <summary>The folder of the first viewer.</summary>
/// <returns>The value of ENV_VIEW_USER_DATA, else <c>%LOCALAPPDATA%\drag-lint\view-host.WebView2</c>.</returns>
function UserDataBase: string;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  Winapi.Windows,
  DRagLint.ViewHost.Trace;

const
  MAX_SLOTS = 64;
  FIRST_EXTRA = 2;
  BROWSER_END_MS = 1200;  { less than the 1500 ms the parent waits before it ends the viewer by force }
  STEP_MS = 50;
  USER_DATA_SUBDIR = 'drag-lint\view-host.WebView2';
  SLOT_LOCK = '\drag-lint.lock';
  BROWSER_LOCK = '\EBWebView\lockfile';  { Chromium keeps it open, not shared, while a browser process uses the folder }

function UserDataBase: string;
begin
  Result := System.SysUtils.GetEnvironmentVariable(ENV_VIEW_USER_DATA);
  if Result = '' then
    Result := IncludeTrailingPathDelimiter(System.SysUtils.GetEnvironmentVariable('LOCALAPPDATA')) + USER_DATA_SUBDIR;
end;

function ExtraFolder(const pBase: string; pSlot: Integer): string;
begin
  Result := pBase + '-' + pSlot.ToString;
end;

{ Whether a browser process still has the folder. }
function BrowserRuns(const pFolder: string): Boolean;
var
  Lock: THandle;
begin
  Lock := CreateFile(PChar(pFolder + BROWSER_LOCK), GENERIC_READ or GENERIC_WRITE, 0, nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  if Lock = INVALID_HANDLE_VALUE then
    Exit(GetLastError not in [ERROR_FILE_NOT_FOUND, ERROR_PATH_NOT_FOUND]);
  CloseHandle(Lock);
  Result := False;
end;

{ The own lock file settles which of two viewers gets the folder; Windows deletes it with its handle, also after a kill. The browser's
  lock tells whether a process of an ended viewer is still there, or an older drag-lint-view.exe, which knows no own lock. }
function TryLock(const pFolder: string): THandle;
begin
  Result := CreateFile(PChar(pFolder + SLOT_LOCK), GENERIC_READ or GENERIC_WRITE, 0, nil, OPEN_ALWAYS,
    FILE_ATTRIBUTE_NORMAL or FILE_FLAG_DELETE_ON_CLOSE, 0);
  if (Result <> INVALID_HANDLE_VALUE) and BrowserRuns(pFolder) then
  begin
    CloseHandle(Result);
    Result := INVALID_HANDLE_VALUE;
  end;
end;

{ False when something holds a file in it, a virus scanner for example; the rest then goes at a later start. }
function TryEmpty(const pFolder: string): Boolean;
var
  Part: string;
begin
  Result := True;
  try
    for Part in TDirectory.GetDirectories(pFolder) do
      TDirectory.Delete(Part, True);
  except
    on EInOutError do
      Result := False;
  end;
end;

{ Empties a folder while its lock is held, so that nobody takes it half removed, and then gives the lock and the folder up. Tries again
  until pWaitMs is over: the browser and its helper processes end a moment after the WebView. }
procedure RemoveLocked(const pFolder: string; pLock: THandle; pWaitMs: Cardinal);
var
  Empty: Boolean;
  Until_: UInt64;
begin
  Until_ := GetTickCount64 + pWaitMs;
  repeat
    Empty := not BrowserRuns(pFolder) and TryEmpty(pFolder);
    if not Empty then
      Sleep(STEP_MS);
  until Empty or (GetTickCount64 > Until_);
  CloseHandle(pLock);
  if Empty then
    Empty := RemoveDirectory(PChar(pFolder));
  Trace('remove ' + pFolder + ' ' + BoolToStr(Empty, True));
end;

constructor TUserDataSlot.Create(const pBase: string);
var
  Slot: Integer;
begin
  inherited Create;
  FFolder := pBase;
  FLock := INVALID_HANDLE_VALUE;
  { ForceDirectories is False too when another viewer makes the folder in the same moment }
  if not ForceDirectories(pBase) and not TDirectory.Exists(pBase) then
    Exit;
  FLock := TryLock(pBase);
  Slot := FIRST_EXTRA;
  while (FLock = INVALID_HANDLE_VALUE) and (Slot <= MAX_SLOTS) do
  begin
    if ForceDirectories(ExtraFolder(pBase, Slot)) then
      FLock := TryLock(ExtraFolder(pBase, Slot));
    if FLock <> INVALID_HANDLE_VALUE then
    begin
      FFolder := ExtraFolder(pBase, Slot);
      FExtra := True;
    end;
    Inc(Slot);
  end;
end;

destructor TUserDataSlot.Destroy;
begin
  if FExtra then
    RemoveLocked(FFolder, FLock, BROWSER_END_MS)
  else if FLock <> INVALID_HANDLE_VALUE then
    CloseHandle(FLock);
  inherited;
end;

class procedure TUserDataSlot.RemoveLeftovers(const pBase: string);
var
  Slot: Integer;
  Folder: string;
  Lock: THandle;
begin
  for Slot := FIRST_EXTRA to MAX_SLOTS do
  begin
    Folder := ExtraFolder(pBase, Slot);
    if not TDirectory.Exists(Folder) then
      Continue;
    Lock := TryLock(Folder);
    if Lock <> INVALID_HANDLE_VALUE then
      RemoveLocked(Folder, Lock, 0);
  end;
end;

end.
