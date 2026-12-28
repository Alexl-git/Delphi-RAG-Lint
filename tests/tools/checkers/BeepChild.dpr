program BeepChild;

{ Opens a window, waits until it was seen, and rings with the kind ParamStr(1): ParamStr(2) beeps, or one message box when that is "box".
  The program under test of DLT.V311nops.Beeps. }

uses
  Winapi.Windows,
  System.SysUtils;

const
  SEEN_MS = 3_000;
  BOX_MS = 1_000;

function MessageBoxTimeout(pWnd: HWND; pText, pCaption: PChar; pType: UINT; pLanguage: Word; pMs: DWORD): Integer; stdcall; external user32 name 'MessageBoxTimeoutW';

begin
  var Window: HWND := CreateWindowEx(0, 'STATIC', 'BeepChild', WS_OVERLAPPED or WS_VISIBLE, 0, 0, 100, 100, 0, 0, HInstance, nil);
  Sleep(SEEN_MS);
  if ParamStr(2) = 'box' then
    MessageBoxTimeout(Window, 'box', 'BeepChild', StrToInt(ParamStr(1)), 0, BOX_MS)
  else
    for var I: Integer := 1 to StrToInt(ParamStr(2)) do
      MessageBeep(StrToInt(ParamStr(1)));
  DestroyWindow(Window);
end.