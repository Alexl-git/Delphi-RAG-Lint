program BeepChild;

{ Opens windows until the watch of the tester has changed the routine that rings, or for a minute, and rings with the kind ParamStr(1): ParamStr(2) beeps, or one message box when that is "box".
  The program under test of DLT.V311nops.Beeps. }

uses
  Winapi.Windows,
  System.SysUtils;

const
  SEEN_MS = 60_000;
  STEP_MS = 250;
  AFTER_MS = 100; // the change itself is one write

  BOX_MS = 1_000;

function MessageBoxTimeout(pWnd: HWND; pText, pCaption: PChar; pType: UINT; pLanguage: Word; pMs: DWORD): Integer; stdcall; external user32 name 'MessageBoxTimeoutW';

function NewWindow: HWND;
begin
  Result := CreateWindowEx(0, 'STATIC', 'BeepChild', WS_OVERLAPPED or WS_VISIBLE, 0, 0, 100, 100, 0, 0, HInstance, nil);
end;

begin
  { a fixed pause was too short on a full machine: the program rang before the tester had got to it }
  var Entry: PByte := GetProcAddress(GetModuleHandle('win32u.dll'), 'NtUserMessageBeep');
  var Original: Byte := Entry^;
  var Window: HWND := NewWindow;
  var Since: UInt64 := GetTickCount64;
  while (Entry^ = Original) and (GetTickCount64 - Since < SEEN_MS) do
  begin
    Sleep(STEP_MS);
    if Entry^ = Original then
      DestroyWindow(NewWindow);
  end;
  Sleep(AFTER_MS);
  if ParamStr(2) = 'box' then
    MessageBoxTimeout(Window, 'box', 'BeepChild', StrToInt(ParamStr(1)), 0, BOX_MS)
  else
    for var I: Integer := 1 to StrToInt(ParamStr(2)) do
      MessageBeep(StrToInt(ParamStr(1)));
  DestroyWindow(Window);
end.