unit uShell;

interface

uses Winapi.Windows, Winapi.ShellAPI, System.SysUtils;
procedure Run(Cmd: AnsiString);
procedure Run2(const AUser: AnsiString);
implementation
procedure Run(Cmd: AnsiString);
begin
  if Cmd = '' then Cmd := 'notepad.exe';
  WinExec(PAnsiChar(Cmd), SW_SHOWNORMAL); // HIT unsafe-shellexecute
end;
procedure Run2(const AUser: AnsiString);
var Cmd: AnsiString;
begin
  Cmd := 'cmd.exe /c type ';
  Insert(AUser, Cmd, Length(Cmd) + 1);
  WinExec(PAnsiChar(Cmd), SW_SHOWNORMAL); // HIT unsafe-shellexecute
end;

end.
