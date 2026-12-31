unit DLT.GuiStop;

/// <summary>Ends a windowed test program by closing its windows, and kills it only when that fails (INTPS26, 2.6).</summary>
/// <remarks>Every VCL program registers names in the global atom table of the logon session (Vcl.Controls: Delphi + process id, ControlOfs +
/// thread id; Vcl.Dialogs: WndProcPtr + thread id) and removes them when it ends by itself. A killed one leaves them there until the user signs out. The table holds 16,384 names; on
/// 2026-12-24 killed test programs had filled it to 15,731. Registration fails at random before the last entry is used: with 570 entries free 2 of 4 programs got no or
/// not all of their atoms, and a VCL program without them cannot find its own controls.
/// This unit only reads the table: it never removes an atom, not even one of a dead process.</remarks>

interface

uses
  Winapi.Windows;

const
  /// <summary>How long a program gets to close before it is killed.</summary>
  GUI_CLOSE_MS = 5_000;
  /// <summary>Below this number of free atoms no GUI test starts.</summary>
  GUI_MIN_FREE_ATOMS = 1_000;
  /// <summary>Start of the line about window tests that could not run for want of atoms.</summary>
  ATOMS_NOT_RUN = 'window tests were NOT RUN: the global atom table is full';
  /// <summary>Set to 1: the table counts as full, so that this end of a run can be tested.</summary>
  PLANT_ATOMS_ENV = 'DLTESTER_PLANT_ATOMS';

type
  /// <summary>Static helpers; the counters are per tester process.</summary>
  TDLGuiStop = class  // dl:ok high-response@d72a -- REVIEWED 2026-12-24 SELFLZ26: one class for everything that ends a GUI test process; most calls are Winapi
  strict private
    class var FKills: Integer;
    class var FNotRun: Integer;
    class function PostCloseToAll(pPid: DWORD): Integer; static;
    class function CloseOnThisDesktop(pProcess: THandle; pPid, pWaitMs: DWORD; out pHadWindow: Boolean): Boolean; static;
  public
    /// <summary>The free-atom limit ShortOfAtoms uses; a test changes it and restores it.</summary>
    class var MinFreeAtoms: Integer; // dl:ok mutable-global-variable@a786 -- REVIEWED 2026-12-24 INTPS26: test seam, the skip is proved with a limit no table can meet
    /// <summary>Closes the visible windows of a process (WM_CLOSE, repeated: a dialog first, then the main window) and waits for its end.</summary>
    /// <param name="pProcess">Handle with SYNCHRONIZE access.</param>
    /// <param name="pPid">Its process id.</param>
    /// <param name="pDesktop">Desktop its windows are on, with or without its window station; '' = the desktop of the calling thread.</param>
    /// <param name="pWaitMs">How long to wait.</param>
    /// <returns>True when the process has ended. False = the caller must kill it; when it had a window, that kill is counted and named on stderr.</returns>
    /// <remarks>A program without a visible window (every console child) returns False at once: nothing is lost for it.</remarks>
    class function CloseWindows(pProcess: THandle; pPid: DWORD; const pDesktop: string = ''; pWaitMs: DWORD = GUI_CLOSE_MS): Boolean; static; // dl:ok default-parameter@26cb -- REVIEWED 2026-12-24 INTPS26: test helper, every caller is rebuilt with it
    /// <summary>Removes the names that ended VCL programs left in the atom table of a station of the tests. A killed one cannot remove them, and the
    /// station is shared by all testers of the logon session, so it does not empty by itself.</summary>
    /// <returns>The count; 0 on the interactive station, whose table is not touched.</returns>
    /// <remarks>A name goes only when Windows knows no process (of any program) or thread with its number at that moment; a number in use again keeps it. One
    /// cleaner at a time in the logon session. The count goes to the error output.</remarks>
    class function ReclaimAtoms: Integer; static;
    /// <summary>Removes one name from the atom table of a station of the tests. Only when no program that uses it runs.</summary>
    /// <param name="pName">The name, in any case.</param>
    /// <returns>True when it is not in the table any more; on the interactive station nothing is removed.</returns>
    class function DropName(const pName: string): Boolean; static;
    /// <summary>Notes that a window test could not run for want of atoms, also one in a second process.</summary>
    class procedure NoteNotRun; static;
    /// <summary>Why this run is not a complete one: the tester then ends with the exit code of a run without a test, which no battery takes for green.</summary>
    /// <returns>Nothing when every window test could run.</returns>
    class function NotRun: TArray<string>; static;
    /// <summary>Whether this process works on the interactive station (WinSta0), where the owner sees the windows.</summary>
    /// <returns>True for the interactive station.</returns>
    class function Interactive: Boolean; static;
    /// <summary>Whether a window and all its parents are shown. In a window station that is not interactive IsWindowVisible is False for every window; there
    /// the WS_VISIBLE styles are read, which is the rule IsWindowVisible applies on the screen.</summary>
    /// <param name="pWnd">The window.</param>
    /// <returns>True when it is shown.</returns>
    class function Shown(pWnd: HWND): Boolean; static;
    /// <summary>The first visible window of a process on the desktop of the calling thread, for a failure message.</summary>
    /// <param name="pPid">Process id.</param>
    /// <returns>Its class and caption, 'none' when there is none.</returns>
    class function WindowsOf(pPid: DWORD): string; static;
    /// <summary>Windowed programs of this run that did not close and had to be killed.</summary>
    /// <returns>The count.</returns>
    class function Kills: Integer; static;
    /// <summary>Unused entries of the global atom table of this session.</summary>
    /// <returns>16,384 minus the string atoms in use.</returns>
    class function FreeAtoms: Integer; static;
    /// <summary>All names in the global atom table now. Windows reuses process and thread ids, so a dead program can have left the very name a new one registers.</summary>
    /// <returns>The names, in table order.</returns>
    class function AtomNames: TArray<string>; static;
    /// <summary>The atoms the VCL of one process registered that are in the table now.</summary>
    /// <param name="pPid">Process id.</param>
    /// <param name="pThread">Id of its main thread.</param>
    /// <param name="pInstance">Its module handle: Windows reuses thread ids, so the name of a dead program can end like this one's.</param>
    /// <returns>Their names: 3 for a running VCL program and for a killed one, none after a clean end.</returns>
    class function VclAtoms(pPid, pThread: DWORD; pInstance: HINST): TArray<string>; static;
    /// <summary>Whether the table is too full to start VCL programs.</summary>
    /// <param name="pWhy">Receives the skip text with the remedy, '' when there is room.</param>
    /// <returns>True when fewer than MinFreeAtoms are free.</returns>
    class function ShortOfAtoms(out pWhy: string): Boolean; static;
    /// <summary>Window station and desktop the calling thread works on, as STARTUPINFO.lpDesktop wants them.</summary>
    /// <returns>E.g. WinSta0\Default. A bare desktop name would start a program on WinSta0, also from a tester in a station of its own.</returns>
    /// <exception cref="EOSError">The name could not be read.</exception>
    class function ThreadDesktop: string; static;
  end;

implementation

uses
  System.Classes,
  System.Diagnostics,
  System.SyncObjs,
  System.SysUtils,
  Winapi.Messages;

const
  FIRST_ATOM = $C000; // string atoms are $C000..$FFFF
  LAST_ATOM = $FFFF;
  TABLE_SIZE = LAST_ATOM - FIRST_ATOM + 1;
  HEX_DIGITS = 8; // the VCL formats every id in an atom name with %.8X
  NAME_CHARS = 256; // an atom or desktop name has at most 255 characters
  ROUND_MS = 500; // between two rounds of WM_CLOSE
  MAX_USERS = 1_000; // how often one name can have been added
  DESKTOP_RIGHTS = DESKTOP_READOBJECTS or DESKTOP_WRITEOBJECTS or DESKTOP_ENUMERATE or DESKTOP_CREATEWINDOW;

type
  TCloseSearch = record
    Pid: DWORD;
    Posted: Integer;
  end;
  PCloseSearch = ^TCloseSearch;

function CloseOne(pWnd: HWND; pSearch: LPARAM): BOOL; stdcall;
var
  Pid: DWORD;
begin
  Result := True;
  GetWindowThreadProcessId(pWnd, Pid);
  if (Pid <> PCloseSearch(pSearch).Pid) or not TDLGuiStop.Shown(pWnd) then
    Exit;
  Inc(PCloseSearch(pSearch).Posted);
  { a disabled window waits for a dialog of its program: the dialog is closed first, this one in a later round }
  if IsWindowEnabled(pWnd) then
    PostMessage(pWnd, WM_CLOSE, 0, 0);
end;

function AtomName(pAtom: Integer): string;
var
  Buffer: array[0..NAME_CHARS - 1] of Char;
begin
  SetString(Result, Buffer, GlobalGetAtomName(ATOM(pAtom), Buffer, NAME_CHARS));
end;

class function TDLGuiStop.PostCloseToAll(pPid: DWORD): Integer;
var
  Search: TCloseSearch;
begin
  Search.Pid := pPid;
  Search.Posted := 0;
  EnumWindows(@CloseOne, LPARAM(@Search));
  Result := Search.Posted;
end;

class function TDLGuiStop.CloseOnThisDesktop(pProcess: THandle; pPid, pWaitMs: DWORD; out pHadWindow: Boolean): Boolean;
var
  Watch: TStopwatch;
begin
  pHadWindow := False;
  Watch := TStopwatch.StartNew;
  repeat
    if PostCloseToAll(pPid) > 0 then
      pHadWindow := True
    else if not pHadWindow then
      Exit(WaitForSingleObject(pProcess, 0) = WAIT_OBJECT_0);
    Result := WaitForSingleObject(pProcess, ROUND_MS) = WAIT_OBJECT_0;
  until Result or (Watch.ElapsedMilliseconds >= pWaitMs);
end;

class function TDLGuiStop.CloseWindows(pProcess: THandle; pPid: DWORD; const pDesktop: string; pWaitMs: DWORD): Boolean;
var
  Ended: Boolean;
  HadWindow: Boolean;
  Desk: HDESK;
begin
  if WaitForSingleObject(pProcess, 0) = WAIT_OBJECT_0 then
    Exit(True);
  Ended := False;
  HadWindow := False;
  if (pDesktop = '') or SameText(pDesktop, ThreadDesktop) then
    Ended := CloseOnThisDesktop(pProcess, pPid, pWaitMs, HadWindow)
  else
  begin
    { windows can be listed and closed only from a thread on their desktop: a watchdog or a tear-down runs on another one }
    Desk := OpenDesktop(PChar(pDesktop.Substring(pDesktop.IndexOf('\') + 1)), 0, False, DESKTOP_RIGHTS); // in the station of this process
    if Desk <> 0 then
    try
      var Worker: TThread := TThread.CreateAnonymousThread(
        procedure  // dl:ok exception-escapes-thread@0487 -- REVIEWED 2026-12-24 SELFLZ26: TThread keeps it in FatalException; the flag the test asserts stays False
        begin
          if SetThreadDesktop(Desk) then
            Ended := CloseOnThisDesktop(pProcess, pPid, pWaitMs, HadWindow);
        end);
      try
        Worker.FreeOnTerminate := False;
        Worker.Start;
        Worker.WaitFor;
      finally
        Worker.Free;
      end;
    finally
      CloseDesktop(Desk);
    end;
  end;
  Result := Ended;
  if HadWindow and not Ended then
    System.Writeln(ErrOutput, Format('DLT.Note: WARNING GUI kill %d of this run: pid %d did not close within %d ms and is killed; a VCL program leaves its 3 global atoms behind, %d are free',
      [TInterlocked.Increment(FKills), pPid, pWaitMs, FreeAtoms]));
end;

class function TDLGuiStop.Interactive: Boolean;
var
  Flags: TUserObjectFlags;
  Needed: DWORD;
begin
  Win32Check(GetUserObjectInformation(GetProcessWindowStation, UOI_FLAGS, @Flags, SizeOf(Flags), Needed));
  Result := (Flags.dwFlags and WSF_VISIBLE) <> 0;
end;

class function TDLGuiStop.Shown(pWnd: HWND): Boolean;
begin
  Result := IsWindowVisible(pWnd);
  if Result or not IsWindow(pWnd) or TDLGuiStop.Interactive then
    Exit;
  var Wnd: HWND := pWnd;
  repeat
    if (GetWindowLongPtr(Wnd, GWL_STYLE) and WS_VISIBLE) = 0 then
      Exit;
    Wnd := GetAncestor(Wnd, GA_PARENT);
  until (Wnd = 0) or (Wnd = GetDesktopWindow);
  Result := True;
end;

class function TDLGuiStop.WindowsOf(pPid: DWORD): string;
var
  Buffer: array[0..NAME_CHARS - 1] of Char;
  Pid: DWORD;
begin
  Result := '';
  var Wnd: HWND := FindWindowEx(0, 0, nil, nil);
  while Wnd <> 0 do
  begin
    GetWindowThreadProcessId(Wnd, Pid);
    if (Pid = pPid) and TDLGuiStop.Shown(Wnd) then
    begin
      var Kind: string;
      SetString(Kind, Buffer, GetClassName(Wnd, Buffer, NAME_CHARS));
      var Caption: string;
      SetString(Caption, Buffer, GetWindowText(Wnd, Buffer, NAME_CHARS));
      Exit(Format('%s "%s"', [Kind, Caption]));
    end;
    Wnd := FindWindowEx(0, Wnd, nil, nil);
  end;
  Result := 'none';
end;

class function TDLGuiStop.Kills: Integer;
begin
  Result := FKills;
end;

class function TDLGuiStop.AtomNames: TArray<string>;
begin
  SetLength(Result, TABLE_SIZE + 1); // one spare: the slot after the last name is written before it is known to be empty
  var Count: Integer := 0;
  for var A: Integer := FIRST_ATOM to LAST_ATOM do
  begin
    Result[Count] := AtomName(A);
    if Result[Count] <> '' then
      Inc(Count);
  end;
  SetLength(Result, Count);
end;

class function TDLGuiStop.FreeAtoms: Integer;  // dl:ok method-order@7308 -- REVIEWED 2026-12-24 SELFLZ26: helper bodies stand before the first caller
begin
  Result := TABLE_SIZE - Length(AtomNames);
end;

class function TDLGuiStop.VclAtoms(pPid, pThread: DWORD; pInstance: HINST): TArray<string>;
begin
  Result := [];
  var ByPid: string := Format('Delphi%.8X', [pPid]);
  var ByThread: string := IntToHex(pInstance, HEX_DIGITS) + IntToHex(pThread, HEX_DIGITS);
  for var Name: string in [ByPid, 'ControlOfs' + ByThread, 'WndProcPtr' + ByThread] do
    if GlobalFindAtom(PChar(Name)) <> 0 then
      Result := Result + [Name];
end;

function OpenThread(pAccess: DWORD; pInherit: BOOL; pThread: DWORD): THandle; stdcall; external kernel32;

{ Alive unless Windows says that the number names nothing, or an ended object. }
function Alive(pId: DWORD; pIsThread: Boolean): Boolean;
const
  QUERY_LIMITED: array[Boolean] of DWORD = ($1000, $800); // PROCESS_ / THREAD_QUERY_LIMITED_INFORMATION
var
  Code: DWORD;
begin
  var Item: THandle := if pIsThread then OpenThread(QUERY_LIMITED[True], False, pId) else OpenProcess(QUERY_LIMITED[False], False, pId);
  if Item = 0 then
    Exit(GetLastError <> ERROR_INVALID_PARAMETER);
  var Known: Boolean := if pIsThread then GetExitCodeThread(Item, Code) else GetExitCodeProcess(Item, Code);
  Result := not Known or (Code = STILL_ACTIVE);
  CloseHandle(Item);
end;

{ Whether a name of the VCL belongs to a process or thread that has ended. }
function LeftBehind(const pName: string): Boolean;
const
  BY_PROCESS = 'Delphi';
  BY_THREAD: array[0..1] of string = ('ControlOfs', 'WndProcPtr');
var
  Id: Integer;
begin
  var ByThread: Boolean := (pName.StartsWith(BY_THREAD[0]) or pName.StartsWith(BY_THREAD[1])) and (pName.Length >= BY_THREAD[0].Length + 2 * HEX_DIGITS);
  Result := (ByThread or pName.StartsWith(BY_PROCESS) and (pName.Length = Length(BY_PROCESS) + HEX_DIGITS)) and TryStrToInt('$' + pName.Substring(pName.Length - HEX_DIGITS), Id) and
    not Alive(DWORD(Id), ByThread);
end;

class function TDLGuiStop.ReclaimAtoms: Integer;
const
  CLEANER = 'Local\DLTester.AtomCleaner'; // one at a time in the logon session
  CLEANER_MS = 60_000;
  MAX_COUNT = 8; // an atom goes when its use count is 0
begin
  Result := 0;
  if Interactive then
    Exit;
  var Turn: THandle := CreateMutex(nil, False, CLEANER);
  if Turn = 0 then
    RaiseLastOSError;
  try
    if WaitForSingleObject(Turn, CLEANER_MS) = WAIT_TIMEOUT then
      Exit;
    try
      for var Item: Integer := FIRST_ATOM to LAST_ATOM do
      begin
        var Name: string := AtomName(Item);
        if (Name = '') or not LeftBehind(Name) then
          Continue;
        for var I: Integer := 1 to MAX_COUNT do
          { read again before each delete: the number of the atom may have gone to another name }
          if AtomName(Item) = Name then
            GlobalDeleteAtom(Item);
        if AtomName(Item) <> Name then
          Inc(Result);
      end;
    finally
      ReleaseMutex(Turn);
    end;
  finally
    CloseHandle(Turn);
  end;
  System.Writeln(ErrOutput, Format('DLTester: ATOMS %d names of ended programs removed from the test station, %d of %d free', [Result, FreeAtoms, TABLE_SIZE]));
end;

class function TDLGuiStop.ShortOfAtoms(out pWhy: string): Boolean;
begin
  var Planted: Boolean := GetEnvironmentVariable(PLANT_ATOMS_ENV) = '1';
  if not Planted and (FreeAtoms < TABLE_SIZE div 2) then
    ReclaimAtoms;
  var Free: Integer := if Planted then 0 else FreeAtoms;
  Result := Free < MinFreeAtoms;
  { not for a test that raised the limit itself }
  if Free < GUI_MIN_FREE_ATOMS then
    NoteNotRun;
  pWhy := if Result then Format('SKIP: only %d of %d global atoms of this logon session are free (at least %d wanted), VCL programs may fail to start; remedy: sign out and in again',
    [Free, TABLE_SIZE, MinFreeAtoms]) else '';
end;

class function TDLGuiStop.DropName(const pName: string): Boolean;
begin
  for var I: Integer := 1 to MAX_USERS do
  begin
    var Item: ATOM := GlobalFindAtom(PChar(pName));
    if (Item = 0) or Interactive then
      Exit(Item = 0);
    GlobalDeleteAtom(Item);
  end;
  Result := GlobalFindAtom(PChar(pName)) = 0;
end;

class procedure TDLGuiStop.NoteNotRun;
begin
  TInterlocked.Increment(FNotRun);
end;

class function TDLGuiStop.NotRun: TArray<string>;
begin
  Result := if FNotRun = 0 then nil else [Format('%s (%d)', [ATOMS_NOT_RUN, FNotRun])];
end;
class function TDLGuiStop.ThreadDesktop: string;

  function NameOf(pObject: THandle): string;
  var
    Buffer: array[0..NAME_CHARS - 1] of Char;
    Needed: DWORD;
  begin
    if not GetUserObjectInformation(pObject, UOI_NAME, @Buffer, SizeOf(Buffer), Needed) then
      RaiseLastOSError;
    Result := PChar(@Buffer);
  end;

begin
  Result := NameOf(GetProcessWindowStation) + '\' + NameOf(GetThreadDesktop(GetCurrentThreadId));
end;
initialization
  TDLGuiStop.MinFreeAtoms := GUI_MIN_FREE_ATOMS;

end.