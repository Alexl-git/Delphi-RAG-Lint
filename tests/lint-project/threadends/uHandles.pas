unit uHandles;

{ Threads made with BeginThread and CreateThread. }

interface

type
  TJob = class
  private
    FThread: THandle;
    FPolled: THandle;
    FWaited: THandle;
    FGone: THandle;
  public
    procedure Start;
    procedure Stop;
  end;

procedure Dropped;
procedure ClosedAtOnce;
procedure LetGoAfterASecond;
procedure LetGoAlthoughAsked;
procedure WaitsToTheEnd;
procedure WaitsInALoop;
procedure WaitsForAll;
procedure Counted;
procedure Announced;
procedure KillsIt;
function HandedOut: THandle;
procedure HandedOn;

implementation

uses
  Winapi.Windows, System.SysUtils, System.SyncObjs;

const
  STOP_MS = 1000;

var
  GRunning: Integer;
  GDone: THandle;

function Work(pData: Pointer): Integer;
begin
  Result:= 0;
end;

function WorkApi(pData: Pointer): DWORD; stdcall;
begin
  Result:= 0;
end;

function CountedWork(pData: Pointer): Integer;
begin
  Result:= 0;
  AtomicDecrement(GRunning);
end;

function AnnouncedWork(pData: Pointer): Integer;
begin
  Result:= 0;
  SetEvent(GDone);
end;

procedure Keep(pThread: THandle);
begin
end;

procedure Dropped;
var
  Id: DWORD;
begin
  BeginThread(nil, 0, Work, nil, 0, Id); // HIT
end;

procedure ClosedAtOnce;
var
  Id: DWORD;
  Thread: THandle;
begin
  CloseHandle(CreateThread(nil, 0, @WorkApi, nil, 0, Id)); // HIT
  Thread:= CreateThread(nil, 0, @WorkApi, nil, 0, Id); // HIT
  SetThreadPriority(Thread, THREAD_PRIORITY_LOWEST);
  if Thread <> 0 then CloseHandle(Thread);
end;

procedure LetGoAfterASecond;
var
  Id: DWORD;
  Thread: THandle;
begin
  Thread:= BeginThread(nil, 0, Work, nil, 0, Id); // HIT
  WaitForSingleObject(Thread, STOP_MS);
  CloseHandle(Thread);
end;

procedure LetGoAlthoughAsked;
var
  Id: DWORD;
  Thread: THandle;
begin
  Thread:= BeginThread(nil, 0, Work, nil, 0, Id); // HIT
  if WaitForSingleObject(Thread, STOP_MS) = WAIT_TIMEOUT then Writeln('still at work');
  CloseHandle(Thread);
end;

procedure WaitsToTheEnd;
var
  Id: DWORD;
  Thread: THandle;
begin
  Thread:= BeginThread(nil, 0, Work, nil, 0, Id);
  if WaitForSingleObject(Thread, STOP_MS) = WAIT_TIMEOUT then Writeln('takes long');
  WaitForSingleObject(Thread, INFINITE);
  CloseHandle(Thread);
end;

procedure WaitsInALoop;
var
  Id: DWORD;
  First, Second: THandle;
  Answer: DWORD;
begin
  First:= BeginThread(nil, 0, Work, nil, 0, Id);
  while WaitForSingleObject(First, STOP_MS) = WAIT_TIMEOUT do Writeln('.');
  CloseHandle(First);
  Second:= BeginThread(nil, 0, Work, nil, 0, Id);
  repeat
    Answer:= MsgWaitForMultipleObjects(1, Second, False, STOP_MS, QS_ALLINPUT);
  until Answer = WAIT_OBJECT_0;
  CloseHandle(Second);
end;

procedure WaitsForAll;
var
  Id: DWORD;
  I: Integer;
  Threads: array [0..1] of THandle;
begin
  for I:= 0 to 1 do Threads[I]:= BeginThread(nil, 0, Work, nil, 0, Id);
  WaitForMultipleObjects(2, @Threads[0], True, INFINITE);
end;

procedure Counted;
var
  Id: DWORD;
begin
  AtomicIncrement(GRunning);
  CloseHandle(BeginThread(nil, 0, CountedWork, nil, 0, Id));
  while GRunning > 0 do Sleep(1);
end;

procedure Announced;
var
  Id: DWORD;
begin
  CloseHandle(BeginThread(nil, 0, @AnnouncedWork, nil, 0, Id));
  WaitForSingleObject(GDone, INFINITE);
end;

procedure KillsIt;
var
  Id: DWORD;
  Thread: THandle;
begin
  Thread:= BeginThread(nil, 0, Work, nil, 0, Id);
  if WaitForSingleObject(Thread, STOP_MS) <> WAIT_OBJECT_0 then TerminateThread(Thread, 1);
  CloseHandle(Thread);
end;

function HandedOut: THandle;
var
  Id: DWORD;
begin
  Result:= BeginThread(nil, 0, Work, nil, 0, Id);
end;

procedure HandedOn;
var
  Id: DWORD;
  Thread: THandle;
begin
  Thread:= BeginThread(nil, 0, Work, nil, 0, Id);
  Keep(Thread);
  Keep(BeginThread(nil, 0, Work, nil, 0, Id));
end;

procedure TJob.Start;
var
  Id: DWORD;
begin
  FThread:= BeginThread(nil, 0, Work, nil, 0, Id); // HIT
  FPolled:= BeginThread(nil, 0, Work, nil, 0, Id); // HIT
  FWaited:= BeginThread(nil, 0, Work, nil, 0, Id);
  FGone:= BeginThread(nil, 0, Work, nil, 0, Id); // HIT
end;

procedure TJob.Stop;
begin
  CloseHandle(FThread);
  if WaitForSingleObject(FPolled, 0) = WAIT_OBJECT_0 then Writeln('ended');
  if WaitForSingleObject(FGone, STOP_MS) = WAIT_TIMEOUT then Exit;
  WaitForSingleObject(FGone, INFINITE);
  WaitForSingleObject(FWaited, INFINITE);
end;

end.
