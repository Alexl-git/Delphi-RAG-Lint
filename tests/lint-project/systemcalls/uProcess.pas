unit uProcess;

interface

uses
  Winapi.Windows, System.SysUtils;

procedure Start(const ACommand: string);

implementation

procedure Start(const ACommand: string);
var
  Command: string;
  Info: TStartupInfo;
  Proc: TProcessInformation;
begin
  Command := ACommand;
  FillChar(Info, SizeOf(Info), 0);
  FillChar(Proc, SizeOf(Proc), 0);
  if not CreateProcess(nil, PChar(Command), nil, nil, False, 0, nil, nil, Info, Proc) then // HIT
    RaiseLastOSError;
end;

procedure StartAndWait(const ACommand: string);
var
  Command: string;
  Info: TStartupInfo;
  Proc: TProcessInformation;
begin
  Command := ACommand;
  Info := Default(TStartupInfo);
  if CreateProcess(nil, PChar(Command), nil, nil, False, 0, nil, nil, Info, Proc) then // HIT
  begin
    WaitForSingleObject(Proc.hProcess, INFINITE);
    CloseHandle(Proc.hProcess);
  end;
end;

procedure WaitOnly(const ACommand: string);
var
  Command: string;
  Info: TStartupInfo;
  Proc: TProcessInformation;
begin
  Command := ACommand;
  Info := Default(TStartupInfo);
  if CreateProcess(nil, PChar(Command), nil, nil, False, 0, nil, nil, Info, Proc) then // HIT
    while WaitForSingleObject(Proc.hProcess, 100) = WAIT_TIMEOUT do Sleep(10);
end;

procedure Closed(const ACommand: string);
var
  Command: string;
  Info: TStartupInfo;
  Proc: TProcessInformation;
begin
  Command := ACommand;
  Info := Default(TStartupInfo);
  if CreateProcess(nil, PChar(Command), nil, nil, False, 0, nil, nil, Info, Proc) then
  begin
    CloseHandle(Proc.hThread);
    CloseHandle(Proc.hProcess);
  end;
end;

procedure ClosedInWith(const ACommand: string);
var
  Command: string;
  Info: TStartupInfo;
  Proc: TProcessInformation;
begin
  Command := ACommand;
  Info := Default(TStartupInfo);
  if CreateProcess(nil, PChar(Command), nil, nil, False, 0, nil, nil, Info, Proc) then
    with Proc do
    begin
      CloseHandle(hThread);
      CloseHandle(hProcess);
    end;
end;

procedure Finish(const AProc: TProcessInformation);
begin
  CloseHandle(AProc.hThread);
  CloseHandle(AProc.hProcess);
end;

procedure HandedOn(const ACommand: string);
var
  Command: string;
  Info: TStartupInfo;
  Proc: TProcessInformation;
begin
  Command := ACommand;
  Info := Default(TStartupInfo);
  if CreateProcess(nil, PChar(Command), nil, nil, False, 0, nil, nil, Info, Proc) then
    Finish(Proc);
end;

function Returned(const ACommand: string): THandle;
var
  Command: string;
  Info: TStartupInfo;
  Proc: TProcessInformation;
begin
  Result := 0;
  Command := ACommand;
  Info := Default(TStartupInfo);
  if CreateProcess(nil, PChar(Command), nil, nil, False, 0, nil, nil, Info, Proc) then
  begin
    CloseHandle(Proc.hThread);
    Result := Proc.hProcess;
  end;
end;

{ the caller owns the record }
function ForTheCaller(const ACommand: string; var AProc: TProcessInformation): Boolean;
var
  Command: string;
  Info: TStartupInfo;
begin
  Command := ACommand;
  Info := Default(TStartupInfo);
  Result := CreateProcess(nil, PChar(Command), nil, nil, False, 0, nil, nil, Info, AProc);
end;

end.
