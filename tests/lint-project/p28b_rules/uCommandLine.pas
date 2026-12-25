unit uCommandLine;

interface

uses
  Winapi.Windows;

procedure Start(pCommand: string);
procedure StartWrong(pCommand: string);

implementation

procedure Start(pCommand: string);
var
  Info: TStartupInfo;
  Proc: TProcessInformation;
begin
  FillChar(Info, SizeOf(Info), 0);
  UniqueString(pCommand);
  if CreateProcess(nil, PChar(pCommand), nil, nil, False, 0, nil, nil, Info, Proc) then
    CloseHandle(Proc.hProcess);
end;

procedure StartWrong(pCommand: string);
var
  Info: TStartupInfo;
  Proc: TProcessInformation;
begin
  FillChar(Info, SizeOf(Info), 0);
  if CreateProcess(nil, PChar(pCommand), nil, nil, False, 0, nil, nil, Info, Proc) then // HIT
    CloseHandle(Proc.hProcess);
end;

end.
