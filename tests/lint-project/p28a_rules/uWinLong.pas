unit uWinLong;

interface

uses
  Winapi.Windows;

procedure Hook(pWnd: HWND; pText: PAnsiChar);

implementation

procedure Hook(pWnd: HWND; pText: PAnsiChar);
begin
  SetWindowLong(pWnd, GWL_STYLE, GetWindowLong(pWnd, GWL_STYLE) or WS_BORDER);
  SetWindowLong(pWnd, GWL_USERDATA, 1);
  Writeln(StrPas(pText)); // HIT
end;

end.
