unit Ticks;

interface

implementation

uses System.SysUtils;

procedure P;
var
  T, D: Cardinal;
  S: string;
begin
  T := GetTickCount;
  T := GetTickCount64;
  if GetTickCount - T > 500 then
    T := 0;
  D := GetTickCount + 500;
  while GetTickCount < D do Sleep(1);
  if D <= GetTickCount then Exit;
  S := Format('tmp_%d_%d', [GetCurrentProcessId, GetTickCount]);
  S := 'seed_' + IntToStr(Int64(GetTickCount));
  Randomize;
  RandSeed := GetTickCount();
  var T1 := GetTickCount;
end;

end.