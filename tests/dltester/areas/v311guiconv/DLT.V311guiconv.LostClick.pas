unit DLT.V311guiconv.LostClick;

/// <summary>A click on a window that is switched off, without the mouse of the person at the machine and without a sound.</summary>
/// <remarks>Windows gives such a click to nobody: it sends WM_SETCURSOR with HTERROR and the mouse message, and its default routine then rings. That
/// ring comes from the kernel, so nothing in the program can swallow it. Here the test sends the same message itself. In the memory of the one
/// editor under test two entries of its import table lead to code of the test: the default routine leaves this one message alone and answers with
/// ANSWER, and the place of the mouse is the one the test names. The press is sent only after a harmless message came back with ANSWER, so it
/// cannot ring when the detour is not there.</remarks>

interface

uses
  Winapi.Windows;

type
  /// <summary>Lost clicks for one program.</summary>
  TLostClick = record
  strict private
    FAt: TPoint;
    FMain: HWND;
  public
    /// <summary>Puts the detour into the program.</summary>
    /// <param name="pMain">Its main window.</param>
    /// <param name="pTarget">The control the click aims at; the middle of it is the place of the mouse from now on.</param>
    /// <returns>False when an entry was not found or the harmless message did not come back the new way: then Press sends nothing.</returns>
    function Aim(pMain, pTarget: HWND): Boolean;
    /// <summary>Sends what Windows sends for a press of the left button while the main window is switched off.</summary>
    /// <returns>False when it was not sent: no detour, or the window is switched on.</returns>
    function Press: Boolean;
    /// <summary>Whether a window of the program lies at the place of the mouse.</summary>
    /// <returns>False when another program covers it.</returns>
    function Lands: Boolean;
  end;

implementation

uses
  Winapi.Messages;

const
  ANSWER = $5EC7;
  ASK_MS = 60_000;
  WORD_BITS = 16;
  HIT_ERROR = $FFFE; // HTERROR as the low word
  AT_HEADER = $3C;   // IMAGE_DOS_HEADER.e_lfanew
  AT_IMPORTS = $90;  // from there: the second data directory of a 64-bit module
  MAX_SLOTS = 4_096; // more than any table of one DLL

type
  { cmp edx,WM_SETCURSOR; jne on; cmp r9w,HTERROR; jne on; mov eax,ANSWER; ret; on: jmp [Original] }
  TDefault = packed record
    Test: array[0..11] of Byte;
    LoadAnswer: Byte;
    Answer: Cardinal;
    Back: Byte;
    Jump: array[0..5] of Byte;
    Original: Pointer;
  end;

  { mov rax,Place; mov [rcx],rax; mov eax,1; ret }
  TMouse = packed record
    Load: array[0..1] of Byte;
    Place: TPoint;
    Store: array[0..8] of Byte;
  end;

  TCode = packed record
    Default: TDefault;
    Mouse: TMouse;
  end;

  TImport = record
    Lookup, Stamp, Chain, Name, Slots: Cardinal;
  end;

const
  TEST_CODE: array[0..11] of Byte = ($83, $FA, WM_SETCURSOR, $75, $0D, $66, $41, $83, $F9, $FE, $75, $06);
  LOAD_ANSWER = $B8;
  BACK = $C3;
  JUMP: array[0..5] of Byte = ($FF, $25, 0, 0, 0, 0);
  LOAD_PLACE: array[0..1] of Byte = ($48, $B8);
  STORE_PLACE: array[0..8] of Byte = ($48, $89, $01, $B8, 1, 0, 0, 0, BACK);

{ Leads every import of pOld in the program at pBase to pNew; how many there were. }
function Redirect(pProcess: THandle; pBase: NativeUInt; pOld, pNew: Pointer): Integer;
var
  Before, Header, Table: DWORD;
  Done: NativeUInt;
  Import: TImport;
  Slot: Pointer;
begin
  Result:= 0;
  if not ReadProcessMemory(pProcess, Pointer(pBase + AT_HEADER), @Header, SizeOf(Header), Done) or
    not ReadProcessMemory(pProcess, Pointer(pBase + Header + AT_IMPORTS), @Table, SizeOf(Table), Done) then Exit;
  while ReadProcessMemory(pProcess, Pointer(pBase + Table), @Import, SizeOf(Import), Done) and (Import.Slots <> 0) do
  begin
    for var I: Cardinal:= 0 to MAX_SLOTS do
    begin
      var Place: Pointer:= Pointer(pBase + Import.Slots + I * SizeOf(Slot));
      if not ReadProcessMemory(pProcess, Place, @Slot, SizeOf(Slot), Done) or (Slot = nil) then Break;
      if (Slot <> pOld) or not VirtualProtectEx(pProcess, Place, SizeOf(Slot), PAGE_READWRITE, Before) then Continue;
      if WriteProcessMemory(pProcess, Place, @pNew, SizeOf(pNew), Done) then Inc(Result);
      VirtualProtectEx(pProcess, Place, SizeOf(Slot), Before, Before);
    end;
    Inc(Table, SizeOf(Import));
  end;
end;

function Detour(pMain: HWND; const pAt: TPoint): Boolean;
var
  Before, Pid: DWORD;
  Code: TCode;
  Done: NativeUInt;
begin
  Result:= False;
  var User: HMODULE:= GetModuleHandle(user32);
  var OldDefault: Pointer:= GetProcAddress(User, 'DefWindowProcW');
  var OldMouse: Pointer:= GetProcAddress(User, 'GetCursorPos');
  Move(TEST_CODE, Code.Default.Test, SizeOf(TEST_CODE));
  Code.Default.LoadAnswer:= LOAD_ANSWER;
  Code.Default.Answer:= ANSWER;
  Code.Default.Back:= BACK;
  Move(JUMP, Code.Default.Jump, SizeOf(JUMP));
  Code.Default.Original:= OldDefault;
  Move(LOAD_PLACE, Code.Mouse.Load, SizeOf(LOAD_PLACE));
  Code.Mouse.Place:= pAt;
  Move(STORE_PLACE, Code.Mouse.Store, SizeOf(STORE_PLACE));
  GetWindowThreadProcessId(pMain, Pid);
  var Process: THandle:= OpenProcess(PROCESS_VM_OPERATION or PROCESS_VM_READ or PROCESS_VM_WRITE or PROCESS_QUERY_INFORMATION, False, Pid);
  if Process = 0 then Exit;
  try
    { it stays as long as the program: a call may be inside }
    var Mem: PByte:= VirtualAllocEx(Process, nil, SizeOf(Code), MEM_COMMIT or MEM_RESERVE, PAGE_READWRITE);
    if (Mem = nil) or not WriteProcessMemory(Process, Mem, @Code, SizeOf(Code), Done) or
      not VirtualProtectEx(Process, Mem, SizeOf(Code), PAGE_EXECUTE_READ, Before) then Exit;
    var Base: NativeUInt:= NativeUInt(GetWindowLongPtr(pMain, GWLP_HINSTANCE));
    Result:= (Redirect(Process, Base, OldDefault, Mem) > 0) and (Redirect(Process, Base, OldMouse, Mem + SizeOf(TDefault)) > 0);
  finally
    CloseHandle(Process);
  end;
end;

{ Sends WM_SETCURSOR for a window that is switched off; the answer. }
function Tell(pMain: HWND; pMouse: Cardinal): NativeInt;
var
  Got: DWORD_PTR;
begin
  Got:= 0;
  if SendMessageTimeout(pMain, WM_SETCURSOR, WPARAM(pMain), LPARAM((pMouse shl WORD_BITS) or HIT_ERROR), SMTO_NORMAL, ASK_MS, @Got) = 0 then Exit(0);
  Result:= NativeInt(Got);
end;

function TLostClick.Aim(pMain, pTarget: HWND): Boolean;
var
  R: TRect;
begin
  FMain:= 0;
  Result:= GetWindowRect(pTarget, R);
  if not Result then Exit;
  FAt:= R.CenterPoint;
  Result:= Detour(pMain, FAt) and (Tell(pMain, WM_MOUSEMOVE) = ANSWER);
  if Result then FMain:= pMain;
end;

function TLostClick.Press: Boolean;
begin
  Result:= (FMain <> 0) and not IsWindowEnabled(FMain);
  if Result then Tell(FMain, WM_LBUTTONDOWN);
end;

function TLostClick.Lands: Boolean;
var
  Hit, Mine: DWORD;
begin
  Hit:= 0;
  GetWindowThreadProcessId(WindowFromPoint(FAt), Hit);
  GetWindowThreadProcessId(FMain, Mine);
  Result:= (FMain <> 0) and (Hit = Mine);
end;

end.
