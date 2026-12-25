unit DRagLint.Console.IndexWatch;

/// <summary>Tells the DL Console that the index of the open project has changed, without polling it.</summary>
/// <remarks>Windows reports a write in the index folder (FindFirstChangeNotification); only then are the sizes and times of the index
/// files compared. A thread waits, the event is raised on the main thread.</remarks>

interface

uses
  System.Classes,
  Winapi.Windows;

type
  /// <summary>Watches one index file.</summary>
  /// <remarks>Create and free it on the main thread.</remarks>
  TDLIndexWatch = class
  strict private
    FDb: string;
    FSeen: string;
    FStop: THandle;
    FThread: TThread;
    FOnChange: TNotifyEvent;
    procedure Look;
    procedure Wait(pChange: THandle);
  public
    /// <summary>Starts watching.</summary>
    /// <param name="pDb">The index file; it may not exist yet, its folder must.</param>
    /// <param name="pOnChange">Raised on the main thread once the file has been quiet for a second after a change.</param>
    constructor Create(const pDb: string; const pOnChange: TNotifyEvent);
    /// <summary>Stops the thread; no event comes after this.</summary>
    destructor Destroy; override;
    /// <summary>What is on screen now belongs to the index as it is: only a later change is reported.</summary>
    procedure Seen;
  end;

/// <summary>Size and time of an index and of its write-ahead log.</summary>
/// <param name="pDb">The index file.</param>
/// <returns>A text that changes when rows are written; a log that is empty or missing counts the same, so reading changes nothing.</returns>
function IndexStamp(const pDb: string): string;  // dl:ok unused-public-symbol@7216 -- REVIEWED 2026-12-25 CONSOLE27: called by the tests, which this index does not hold

implementation

uses
  System.IOUtils,
  System.SysUtils;

const
  QUIET_MS = 1000;
  WAL = '-wal';

function FileStamp(const pFile: string): string;
var
  Data: TWin32FileAttributeData;
begin
  Result := '-';
  if GetFileAttributesEx(PChar(pFile), GetFileExInfoStandard, @Data) and (Data.nFileSizeLow or Data.nFileSizeHigh <> 0) then
    Result := Format('%x.%x.%x.%x', [Data.nFileSizeHigh, Data.nFileSizeLow, Data.ftLastWriteTime.dwHighDateTime,
      Data.ftLastWriteTime.dwLowDateTime]);
end;

function IndexStamp(const pDb: string): string;
begin
  Result := FileStamp(pDb) + '|' + FileStamp(pDb + WAL);
end;

constructor TDLIndexWatch.Create(const pDb: string; const pOnChange: TNotifyEvent);
var
  Change: THandle;
begin
  inherited Create;
  FDb := pDb;
  FOnChange := pOnChange;
  Seen;
  Change := FindFirstChangeNotification(PChar(TPath.GetDirectoryName(pDb)), False, FILE_NOTIFY_CHANGE_LAST_WRITE or FILE_NOTIFY_CHANGE_SIZE);  // dl:ok handle-leak@699e -- REVIEWED 2026-12-25 CONSOLE27: Wait closes it in its finally, on the thread that uses it
  if Change = INVALID_HANDLE_VALUE then
    Exit; { no such folder, or a drive that cannot report: the Refresh buttons still work }
  FStop := CreateEvent(nil, True, False, nil);
  FThread := TThread.CreateAnonymousThread(
    procedure  // dl:ok exception-escapes-thread@0487 -- REVIEWED 2026-12-25 CONSOLE27: Wait calls Windows functions only and queues Look to the main thread
    begin
      Wait(Change);
    end);
  FThread.FreeOnTerminate := False;
  FThread.Start;
end;

destructor TDLIndexWatch.Destroy;
begin
  if FThread <> nil then
  begin
    SetEvent(FStop);  // dl:ok ignored-must-use-result@131c -- REVIEWED 2026-12-25 CONSOLE27: an event this object made and still owns
    FThread.WaitFor;
    TThread.RemoveQueuedEvents(FThread);
    FThread.Free;
    CloseHandle(FStop);
  end;
  inherited;
end;

procedure TDLIndexWatch.Wait(pChange: THandle);
var
  Handles: array[0..1] of THandle;
  Changed: Boolean;
begin
  try
    Handles[0] := FStop;
    Handles[1] := pChange;
    Changed := False;
    while True do
      case WaitForMultipleObjects(Length(Handles), @Handles, False, if Changed then QUIET_MS else INFINITE) of
        WAIT_OBJECT_0 + 1:
          begin
            Changed := True;
            if not FindNextChangeNotification(pChange) then
              Exit;
          end;
        WAIT_TIMEOUT:
          begin
            Changed := False;
            TThread.Queue(FThread, Look);
          end;
      else
        Exit;
      end;
  finally
    FindCloseChangeNotification(pChange);
  end;
end;

procedure TDLIndexWatch.Look;
begin
  if Assigned(FOnChange) and (IndexStamp(FDb) <> FSeen) then
    FOnChange(Self);
end;

procedure TDLIndexWatch.Seen;
begin
  FSeen := IndexStamp(FDb);
end;

end.
