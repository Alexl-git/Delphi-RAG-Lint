unit uRtCmd;

{ Fixture of createprocess-unquoted-path (2.7 tail). A line marked HIT must carry the rule; every other line must not. }

interface

uses
  Winapi.Windows, System.SysUtils;

procedure RunHits(const ADir, CmdExe, Cmd: string; var ASi: TStartupInfo; var APi: TProcessInformation);
procedure RunSilent(const ADir, pCmd, AArgs: string; var ASi: TStartupInfo; var APi: TProcessInformation);

implementation

procedure RunHits(const ADir, CmdExe, Cmd: string; var ASi: TStartupInfo; var APi: TProcessInformation);
var
  LCmd, LDir, LLong: string;
begin
  CreateProcess(nil, PChar(CmdExe + ' -x'), nil, nil, False, 0, nil, nil, ASi, APi); // HIT
  LCmd:= Cmd + ' ' + ADir;
  CreateProcess(nil, PChar(LCmd), nil, nil, False, 0, nil, nil, ASi, APi); // HIT
  LDir:= ADir + '\bin';
  LLong:= LDir + '\app.exe -x';
  CreateProcess(nil, PChar(LLong), nil, nil, False, 0, nil, nil, ASi, APi); // HIT
  CreateProcess(nil, PChar(GetEnvironmentVariable('TOOLDIR') + '\a.exe -x'), nil, nil, False, 0, nil, nil, ASi, APi); // HIT
end;

procedure RunSilent(const ADir, pCmd, AArgs: string; var ASi: TStartupInfo; var APi: TProcessInformation);
var
  LBuf, LDir, LLong, LExe, LShell, LRun, ComSpec: string;
begin
  LBuf:= pCmd + AArgs;
  CreateProcess(nil, PChar(LBuf), nil, nil, False, 0, nil, nil, ASi, APi);
  LDir:= ExtractShortPathName(ADir) + '\bin';
  LLong:= LDir + '\app.exe -x';
  CreateProcess(nil, PChar(LLong), nil, nil, False, 0, nil, nil, ASi, APi);
  CreateProcess(nil, PChar(ExtractShortPathName(ADir) + '\app.exe'), nil, nil, False, 0, nil, nil, ASi, APi);
  CreateProcess(nil, PChar(string(PChar(ComSpec)) + ' /C ' + AArgs), nil, nil, False, 0, nil, nil, ASi, APi);
  LShell:= GetEnvironmentVariable('ComSpec');
  LRun:= LShell + ' /C ' + AArgs;
  CreateProcess(nil, PChar(LRun), nil, nil, False, 0, nil, nil, ASi, APi);
  LExe:= '"' + ADir + '\app.exe"';
  CreateProcess(nil, PChar(LExe + ' -x'), nil, nil, False, 0, nil, nil, ASi, APi);
end;

end.
