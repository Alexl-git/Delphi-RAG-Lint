unit uLaunch;
interface
uses Winapi.Windows;
procedure Launch(AElevate: Boolean; Cmd: string);
procedure LaunchCopy(Cmd: string);
procedure LaunchLate(Cmd: string);
implementation
procedure Launch(AElevate: Boolean; Cmd: string);
var SI: TStartupInfo; PI: TProcessInformation;
begin
  FillChar(SI, SizeOf(SI), 0);
  SI.cb := SizeOf(SI);
  Cmd := 'notepad.exe';
  if AElevate then
    UniqueString(Cmd);
  CreateProcess(nil, PChar(Cmd), nil, nil, False, 0, nil, nil, SI, PI); // HIT createprocess-readonly-commandline
end;
procedure LaunchCopy(Cmd: string);
var SI: TStartupInfo; PI: TProcessInformation;
begin
  FillChar(SI, SizeOf(SI), 0);
  UniqueString(Cmd);
  if Cmd <> '' then
    CreateProcess(nil, PChar(Cmd), nil, nil, False, 0, nil, nil, SI, PI); // OK createprocess-readonly-commandline
end;
procedure LaunchLate(Cmd: string);
var SI: TStartupInfo; PI: TProcessInformation;
begin
  FillChar(SI, SizeOf(SI), 0);
  CreateProcess(nil, PChar(Cmd), nil, nil, False, 0, nil, nil, SI, PI); // HIT createprocess-readonly-commandline
  UniqueString(Cmd);
end;
end.
