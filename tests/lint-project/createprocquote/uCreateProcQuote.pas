unit uCreateProcQuote;

{ Fixture of createprocess-unquoted-path. A line marked HIT must carry the rule; every other line must not. }

interface

uses
  Winapi.Windows, Winapi.ShellAPI, System.SysUtils, System.IOUtils;

procedure RunHits(const ADir: string; var ASi: TStartupInfo; var APi: TProcessInformation);
procedure RunQuoted(const ADir: string; var ASi: TStartupInfo; var APi: TProcessInformation);
procedure RunSilent(const ADir, AArg: string; var ASi: TStartupInfo; var APi: TProcessInformation);

implementation

const
  CTool = 'C:\Tools\t.exe';

procedure RunHits(const ADir: string; var ASi: TStartupInfo; var APi: TProcessInformation);
var
  LCmd: string;
begin
  CreateProcess(nil, PChar(ADir + '\app.exe -x'), nil, nil, False, 0, nil, nil, ASi, APi); // HIT
  LCmd:= ADir + '\app.exe -x';
  CreateProcess(nil, PChar(LCmd), nil, nil, False, 0, nil, nil, ASi, APi); // HIT
  WinExec(PAnsiChar(AnsiString(ADir + '\app.exe -x')), SW_SHOW); // HIT
  CreateProcess(nil, PChar('C:\Program Files\Tool\t.exe -x'), nil, nil, False, 0, nil, nil, ASi, APi); // HIT
  CreateProcessW(nil, PChar(TPath.Combine(ADir, 'a.exe') + ' -x'), nil, nil, False, 0, nil, nil, ASi, APi); // HIT
  CreateProcess(nil, PChar(ExtractFilePath(ParamStr(0)) + 'x.exe'), nil, nil, False, 0, nil, nil, ASi, APi); // HIT
end;

procedure RunQuoted(const ADir: string; var ASi: TStartupInfo; var APi: TProcessInformation);
var
  LCmd: string;
begin
  CreateProcess(nil, PChar('"' + ADir + '\app.exe" -x'), nil, nil, False, 0, nil, nil, ASi, APi);
  CreateProcess(nil, PChar(AnsiQuotedStr(ADir + '\app.exe', '"') + ' -x'), nil, nil, False, 0, nil, nil, ASi, APi);
  LCmd:= '"' + ADir + '\app.exe" -x';
  CreateProcess(nil, PChar(LCmd), nil, nil, False, 0, nil, nil, ASi, APi);
  CreateProcess(PChar(ADir + '\app.exe'), PChar(ADir + '\app.exe -x'), nil, nil, False, 0, nil, nil, ASi, APi);
  CreateProcess(nil, PChar('"C:\Program Files\Tool\t.exe" -x'), nil, nil, False, 0, nil, nil, ASi, APi);
end;

procedure RunSilent(const ADir, AArg: string; var ASi: TStartupInfo; var APi: TProcessInformation);
var
  LCmd: string;
begin
  CreateProcess(nil, PChar('C:\Tools\t.exe -x'), nil, nil, False, 0, nil, nil, ASi, APi);
  CreateProcess(nil, PChar('C:\Tools\t.exe ' + AArg), nil, nil, False, 0, nil, nil, ASi, APi);
  CreateProcess(nil, PChar(CTool + ' -x'), nil, nil, False, 0, nil, nil, ASi, APi);
  CreateProcess(nil, PChar(AArg), nil, nil, False, 0, nil, nil, ASi, APi);
  CreateProcess(nil, PChar(Format('"%s" -x', [ADir])), nil, nil, False, 0, nil, nil, ASi, APi);
  ShellExecute(0, 'open', PChar(ADir + '\app.exe'), nil, nil, SW_SHOW);
  LCmd:= ADir + '\a.exe';
  LCmd:= LCmd + ' -x';
  CreateProcess(nil, PChar(LCmd), nil, nil, False, 0, nil, nil, ASi, APi);
  WinExec('C:\Tools\t.exe', SW_SHOW);
end;

end.
