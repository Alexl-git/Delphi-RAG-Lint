unit DLB.Stop;

/// <summary>`DLBattery stop`: ends a running DLBattery with everything it started, and leaves no process and no temp folder.</summary>
/// <remarks>Every run listens on an event named after its process id and shows its checkout in a shared memory block of the same name; both are gone
/// with the process, so there is no file that can be stale. On a stop the run starts nothing more, asks each tester to end after its test (it then
/// cleans up itself), and after the grace time ends the jobs, that is each tester with its engines and compilers. Exit code of the stopped run: 4.</remarks>

interface

uses
  System.SysUtils;

type
  /// <summary>The side of the run.</summary>
  /// <remarks>Listen once, Finish once, both from the main thread.</remarks>
  TDLBStop = class
  public
    /// <summary>From now on this process can be stopped.</summary>
    /// <param name="pRepo">The checkout it works for; '' = unknown, then only --pid finds it.</param>
    /// <param name="pWhat">Its arguments, for --list.</param>
    class procedure Listen(const pRepo, pWhat: string); static;
    /// <summary>Ends the listening. After a stop: waits for the ended processes, deletes the temp folders of their testers and says what is left.</summary>
    /// <param name="pExit">The exit code of the run.</param>
    /// <returns>pExit; DLB_EXIT_STOPPED after a stop.</returns>
    class function Finish(pExit: Integer): Integer; static;
    /// <summary>The verb stop: [--repo dir] [--pid N] [--grace-sec N] [--list].</summary>
    /// <param name="pRepo">The checkout whose runs are meant when pPid is 0.</param>
    /// <param name="pPid">One run, of whatever checkout; 0 = all runs of pRepo.</param>
    /// <param name="pGraceSec">Seconds a tester gets to end its test.</param>
    /// <param name="pList">Only name the runs, of every checkout.</param>
    /// <returns>0 = none runs any more, 1 = something was left (it is named), 5 = pPid is no run.</returns>
    class function StopRuns(const pRepo: string; pPid: Cardinal; pGraceSec: Integer; pList: Boolean): Integer; static;
  end;

const
  /// <summary>Exit code of a run that was stopped; the tester has the same (DLT.RunLogger).</summary>
  DLB_EXIT_STOPPED = 4;
  /// <summary>Seconds a tester gets to end its test when --grace-sec is not given.</summary>
  DLB_STOP_GRACE_SEC = 20;

implementation

uses
  Winapi.Windows,
  Winapi.TlHelp32,
  System.Classes,
  System.IOUtils,
  System.Generics.Collections,
  DLB.Report,
  DLB.Spawn,
  DLT.Progress,
  DLT.Temp;

const
  EVENT_NAME = 'Local\DLBattery-stop-%d';
  BLOCK_NAME = 'Local\DLBattery-run-%d';
  TEXT_LENGTH = 2048;
  SLICE_MS = 250;
  ASK_MS = 1000;
  GONE_MS = 20000;
  { on top of the grace time: a full machine is slow in deleting a few thousand files }
  RUN_END_MS = 180000;
  MS_PER_SEC = 1000;
  EXIT_LEFT = 1;
  EXIT_NO_RUN = 5;

type
  TText = array[0..TEXT_LENGTH - 1] of Char;

  TBlock = record
    GraceSec: Integer;
    Repo: TText;
    What: TText;
    Left: TText;
  end;
  PBlock = ^TBlock;

  { Waits for the stop; then no further start, ask the testers, end what is left. }
  TWatcher = class(TThread)
  strict private
    FRequest, FDone, FMapping: THandle;
    FBlock: PBlock;
    FFrom: string;
    FSeen: TDictionary<Cardinal, THandle>;
    procedure Note;
    procedure Ask;
    procedure EndTheRun;
  protected
    procedure Execute; override;
  public
    constructor Create(const pRepo, pWhat: string);
    destructor Destroy; override;
    procedure EndWatch;
    procedure SweepTesters(pInto: TStrings);
  end;

var
  GWatcher: TWatcher;

procedure Put(var pInto: TText; const pText: string);
begin
  StrLCopy(PChar(@pInto[0]), PChar(pText), High(pInto));
end;

constructor TWatcher.Create(const pRepo, pWhat: string);
begin
  FSeen:= TDictionary<Cardinal, THandle>.Create;
  FFrom:= FormatDateTime('yyyymmdd-hhnnss', Now);
  FMapping:= CreateFileMapping(INVALID_HANDLE_VALUE, nil, PAGE_READWRITE, 0, SizeOf(TBlock), PChar(Format(BLOCK_NAME, [GetCurrentProcessId])));
  if FMapping = 0 then RaiseLastOSError;
  FBlock:= MapViewOfFile(FMapping, FILE_MAP_ALL_ACCESS, 0, 0, SizeOf(TBlock));
  if FBlock = nil then RaiseLastOSError;
  Put(FBlock.Repo, pRepo);
  Put(FBlock.What, pWhat);
  FBlock.GraceSec:= DLB_STOP_GRACE_SEC;
  FDone:= CreateEvent(nil, True, False, nil);
  FRequest:= CreateEvent(nil, True, False, PChar(Format(EVENT_NAME, [GetCurrentProcessId]))); { the last one: who finds it finds the block }
  if (FDone = 0) or (FRequest = 0) then RaiseLastOSError;
  inherited Create(False);
end;

destructor TWatcher.Destroy;
begin
  if FDone <> 0 then SetEvent(FDone); { inherited waits for the thread }
  inherited;
  if Assigned(FSeen) then
    for var H: THandle in FSeen.Values do CloseHandle(H);
  FSeen.Free;
  if FBlock <> nil then UnmapViewOfFile(FBlock);
  for var H: THandle in [FRequest, FDone, FMapping] do
    if H <> 0 then CloseHandle(H);
end;

procedure TWatcher.EndWatch;
begin
  SetEvent(FDone);
  WaitFor;
end;

{ A handle, not the number: Windows gives the number of an ended process away again. }
procedure TWatcher.Note;
begin
  for var Pid: Cardinal in TDLBChild.LivePids do
  begin
    if FSeen.ContainsKey(Pid) then Continue;
    var H: THandle:= OpenProcess(Winapi.Windows.SYNCHRONIZE, False, Pid);
    if H <> 0 then FSeen.Add(Pid, H);
  end;
end;

procedure TWatcher.Ask;
begin
  for var Pid: Cardinal in FSeen.Keys do
  begin
    var Pipe: string:= TDLStatusClient.PipeNameOf(Pid);
    var Answer: string;
    if WaitNamedPipe(PChar(Pipe), 1) then TDLStatusClient.Ask(Pipe, 'stop', ASK_MS, Answer); { no pipe = no tester, or it is just answering }
  end;
end;

procedure TWatcher.EndTheRun;
begin
  TDLBReport.Say(Format('STOP requested: nothing more is started, each tester has %d s to end its test', [FBlock.GraceSec]));
  TDLBChild.Close;
  var Until_: UInt64:= GetTickCount64 + UInt64(FBlock.GraceSec) * MS_PER_SEC;
  repeat
    Note;
    Ask;
  until (WaitForSingleObject(FDone, SLICE_MS) = WAIT_OBJECT_0) or (GetTickCount64 >= Until_);
  while WaitForSingleObject(FDone, 0) <> WAIT_OBJECT_0 do  // dl:ok thread-loop-without-terminated@ad3d -- TESTS312: FDone is the end of this thread
  begin
    Note;
    TDLBChild.KillAll; { again and again: a child that was being started a moment ago is in its job only now }
    Sleep(SLICE_MS);
  end;
end;

procedure TWatcher.Execute;
var
  Wait: array[0..1] of THandle;
begin
  Wait[0]:= FDone;
  Wait[1]:= FRequest;
  if WaitForMultipleObjects(Length(Wait), @Wait[0], False, INFINITE) = WAIT_OBJECT_0 then Exit;
  try
    EndTheRun;
  except
    on E: Exception do TDLBReport.Say(Format('the stop failed, %s: %s', [E.ClassName, E.Message]));
  end;
end;

{ A tester that was ended by its job could not delete its run root <base>\yyyymmdd-hhnnss-<pid>. Its number and a start after ours make it one of ours. }
procedure TWatcher.SweepTesters(pInto: TStrings);
begin
  for var P: TPair<Cardinal, THandle> in FSeen do
    if WaitForSingleObject(P.Value, GONE_MS) <> WAIT_OBJECT_0 then pInto.Add('process ' + P.Key.ToString);
  var Base: string:= TDLTemp.DefaultBase;
  if TDirectory.Exists(Base) then
    for var D: string in TDirectory.GetDirectories(Base) do
    begin
      var Name: string:= ExtractFileName(D);
      if not FSeen.ContainsKey(TDLTemp.PidOfRunName(Name)) or (CompareStr(Name, FFrom) < 0) or not (TFile.Exists(TPath.Combine(D, DLT_RUN_MARKER)) or TFile.Exists(TPath.Combine(D, DLT_KEPT_MARKER))) then Continue;
      if not TDLTemp.DeleteTree(D) then pInto.Add('folder ' + D + ': ' + TDLTemp.Remnant(D));
    end;
  Put(FBlock.Left, pInto.Text.Trim);
end;

{ TDLBStop }

class procedure TDLBStop.Listen(const pRepo, pWhat: string);
begin
  GWatcher:= TWatcher.Create(pRepo, pWhat);
end;

class function TDLBStop.Finish(pExit: Integer): Integer;
begin
  Result:= pExit;
  if GWatcher = nil then Exit;
  GWatcher.EndWatch;
  if TDLBChild.Closed then
  begin
    Result:= DLB_EXIT_STOPPED;
    var Left: TStringList:= TStringList.Create;
    try
      GWatcher.SweepTesters(Left);
      for var L: string in Left do TDLBReport.Say('  left behind: ' + L);
      TDLBReport.Say(if Left.Count = 0 then 'STOPPED: no process and no temp folder is left' else 'STOPPED');
    finally
      Left.Free;
    end;
  end;
  FreeAndNil(GWatcher);
end;

type
  TRun = record
    Pid: Cardinal;
    Process, Request, Mapping: THandle;
    Block: PBlock;
    procedure Close;
  end;

procedure TRun.Close;
begin
  if Block <> nil then UnmapViewOfFile(Block);
  for var H: THandle in [Process, Request, Mapping] do
    if H <> 0 then CloseHandle(H);
end;

function Open(pPid: Cardinal; out pRun: TRun): Boolean;
begin
  pRun:= Default(TRun);
  pRun.Pid:= pPid;
  pRun.Request:= OpenEvent(EVENT_MODIFY_STATE, False, PChar(Format(EVENT_NAME, [pPid])));
  if pRun.Request = 0 then Exit(False);
  pRun.Process:= OpenProcess(SYNCHRONIZE or PROCESS_TERMINATE, False, pPid);
  pRun.Mapping:= OpenFileMapping(FILE_MAP_ALL_ACCESS, False, PChar(Format(BLOCK_NAME, [pPid])));
  if pRun.Mapping <> 0 then pRun.Block:= MapViewOfFile(pRun.Mapping, FILE_MAP_ALL_ACCESS, 0, 0, SizeOf(TBlock));
  Result:= (pRun.Process <> 0) and (pRun.Block <> nil);
  if not Result then pRun.Close;
end;

function AllPids: TArray<Cardinal>;
var
  E: TProcessEntry32;
begin
  Result:= nil;
  var Snap: THandle:= CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snap = INVALID_HANDLE_VALUE then RaiseLastOSError;
  try
    E.dwSize:= SizeOf(E);
    var More: Boolean:= Process32First(Snap, E);
    while More do
    begin
      if E.th32ProcessID <> GetCurrentProcessId then Result:= Result + [E.th32ProcessID];
      More:= Process32Next(Snap, E);
    end;
  finally
    CloseHandle(Snap);
  end;
end;

{ Asks one run and waits for its end. True = nothing is left of it. }
function EndRun(const pRun: TRun; pGraceSec: Integer): Boolean;
begin
  pRun.Block.GraceSec:= pGraceSec;
  TDLBReport.Say(Format('stopping %d: %s', [pRun.Pid, PChar(@pRun.Block.What[0])]));
  SetEvent(pRun.Request);
  if WaitForSingleObject(pRun.Process, DWORD(pGraceSec) * MS_PER_SEC + RUN_END_MS) <> WAIT_OBJECT_0 then
  begin
    TerminateProcess(pRun.Process, DLB_EXIT_STOPPED); { its jobs close with it, so its children end too }
    TDLBReport.Say(Format('%d did not end by itself and was ended; its temp folders (dltester-run-%d-*) may be left', [pRun.Pid, pRun.Pid]));
    Exit(False);
  end;
  var Left: string:= PChar(@pRun.Block.Left[0]);
  Result:= Left = '';
  TDLBReport.Say(Format('%d ended%s', [pRun.Pid, if Result then ', nothing is left' else '; left behind: ' + Left]));
end;

class function TDLBStop.StopRuns(const pRepo: string; pPid: Cardinal; pGraceSec: Integer; pList: Boolean): Integer;
var
  R: TRun;
begin
  Result:= 0;
  var Found: Integer:= 0;
  var Pids: TArray<Cardinal>:= [pPid];
  if pPid = 0 then Pids:= AllPids;
  for var Pid: Cardinal in Pids do
  begin
    if not Open(Pid, R) then Continue;
    try
      var Repo: string:= PChar(@R.Block.Repo[0]);
      if (pPid = 0) and not pList and not SameText(Repo, pRepo) then Continue;
      Inc(Found);
      if pList then TDLBReport.Say(Format('%d'#9'%s'#9'%s', [Pid, Repo, PChar(@R.Block.What[0])]))
      else if not EndRun(R, pGraceSec) then Result:= EXIT_LEFT;
    finally
      R.Close;
    end;
  end;
  if Found > 0 then Exit;
  if pPid <> 0 then
  begin
    TDLBReport.Say(Format('%d is no DLBattery run that can be stopped (ended, or built before there was a stop)', [pPid]));
    Exit(EXIT_NO_RUN);
  end;
  TDLBReport.Say(if pList then 'no DLBattery run' else 'no DLBattery run of ' + pRepo);
end;

initialization

finalization
  FreeAndNil(GWatcher);

end.