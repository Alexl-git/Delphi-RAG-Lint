unit Ticks;

interface

implementation

uses System.SysUtils;

procedure P;
var
  T: Cardinal;
  S: string;
begin
  T := GetTickCount;
  T := GetTickCount64;
  if GetTickCount - T > 500 then
    T := 0;
  T := GetTickCount + 500;
  while GetTickCount < T do Sleep(1);
  if T <= GetTickCount then Exit;
  S := Format('tmp_%d_%d', [GetCurrentProcessId, GetTickCount]);
  S := 'seed_' + IntToStr(Int64(GetTickCount));
  Randomize;
  RandSeed := GetTickCount();
  var T1 := GetTickCount;
end;

end.