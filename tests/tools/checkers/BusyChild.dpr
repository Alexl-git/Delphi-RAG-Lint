program BusyChild;

{ Works the processor for some seconds, writes nothing and ends with the exit code it is given: BusyChild <seconds> <exit code>. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows,
  System.SysUtils;

begin
  var Stop: UInt64:= GetTickCount64 + UInt64(StrToInt(ParamStr(1))) * MSecsPerSec;
  while GetTickCount64 < Stop do;
  Halt(StrToInt(ParamStr(2)));
end.
