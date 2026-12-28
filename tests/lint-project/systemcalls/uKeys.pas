unit uKeys;

interface

uses
  Winapi.Windows;

implementation

function ShiftDown: Boolean;
begin
  Result := GetKeyState(VK_SHIFT) <> 0; // HIT
end;

function ControlDown: Boolean;
begin
  Result := GetAsyncKeyState(VK_CONTROL) = 1; // HIT
end;

function NotAlt: Boolean;
begin
  Result := 0 = GetAsyncKeyState(VK_MENU); // HIT
end;

function Right: Boolean;
begin
  Result := (GetKeyState(VK_SHIFT) < 0) or ((GetKeyState(VK_CONTROL) and $8000) <> 0) or (GetAsyncKeyState(VK_MENU) >= 0);
end;

{ the lowest bit is the state of the lamp }
function CapsLockOn: Boolean;
begin
  Result := GetKeyState(VK_CAPITAL) = 1;
end;

end.
