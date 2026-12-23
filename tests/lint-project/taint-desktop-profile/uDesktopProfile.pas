unit uDesktopProfile;

{ 2.4 FPFIX24-5B fixture: the opt-in "desktop" taint source profile. Every marked line is a sink site.
  `// LOCAL rule`: the value comes from a "local" source row (command line, environment, own registry / INI,
  a file dialog): ONE finding of that rule under the default (strict) profile, NONE under desktop.
  `// FIRES rule`: typed text or a network read: ONE finding under both profiles (the positive controls). }

interface

procedure CmdFromParamStr;
procedure CmdFromCommandLine;
procedure CmdFromEnv;
procedure CmdFromRegistry;
procedure CmdFromIni;
procedure CmdFromDialog;
procedure PathFromEnv;
procedure PathFromIni;
procedure CmdFromEdit;
procedure CmdFromSocket;
procedure PathFromEdit;

implementation

uses
  Winapi.Windows, Winapi.ShellAPI, System.SysUtils, System.IniFiles, System.Win.Registry, Vcl.StdCtrls,
  Vcl.Dialogs, IdIOHandler;

var
  Edit1: TEdit;
  OpenDialog1: TOpenDialog;
  Ini: TIniFile;
  Reg: TRegistry;
  IO: TIdIOHandler;

procedure CmdFromParamStr;
var
  SI: TStartupInfo;
  PI: TProcessInformation;
begin
  CreateProcess(nil, PChar(ParamStr(1)), nil, nil, False, 0, nil, nil, SI, PI); // LOCAL taint-command-injection
end;

procedure CmdFromCommandLine;
var
  SI: TStartupInfo;
  PI: TProcessInformation;
begin
  CreateProcess(nil, GetCommandLine, nil, nil, False, 0, nil, nil, SI, PI); // LOCAL taint-command-injection
end;

procedure CmdFromEnv;
var
  SI: TStartupInfo;
  PI: TProcessInformation;
begin
  CreateProcess(nil, PChar(GetEnvironmentVariable('MY_TOOL')), nil, nil, False, 0, nil, nil, SI, PI); // LOCAL taint-command-injection
end;

procedure CmdFromRegistry;
var
  SI: TStartupInfo;
  PI: TProcessInformation;
begin
  CreateProcess(nil, PChar(Reg.ReadString('Tool')), nil, nil, False, 0, nil, nil, SI, PI); // LOCAL taint-command-injection
end;

procedure CmdFromIni;
var
  SI: TStartupInfo;
  PI: TProcessInformation;
begin
  CreateProcess(nil, PChar(Ini.ReadString('Tools', 'Diff', '')), nil, nil, False, 0, nil, nil, SI, PI); // LOCAL taint-command-injection
end;

procedure CmdFromDialog;
begin
  ShellExecute(0, 'open', PChar(OpenDialog1.FileName), nil, nil, SW_SHOWNORMAL); // LOCAL taint-command-injection
end;

procedure PathFromEnv;
begin
  DeleteFile(GetEnvironmentVariable('MY_CACHE') + '\x.tmp'); // LOCAL taint-path-traversal
end;

procedure PathFromIni;
begin
  DeleteFile(Ini.ReadString('Paths', 'Cache', '') + '\x.tmp'); // LOCAL taint-path-traversal
end;

procedure CmdFromEdit;
var
  SI: TStartupInfo;
  PI: TProcessInformation;
begin
  CreateProcess(nil, PChar(Edit1.Text), nil, nil, False, 0, nil, nil, SI, PI); // FIRES taint-command-injection
end;

procedure CmdFromSocket;
var
  SI: TStartupInfo;
  PI: TProcessInformation;
begin
  CreateProcess(nil, PChar(IO.ReadLn), nil, nil, False, 0, nil, nil, SI, PI); // FIRES taint-command-injection
end;

procedure PathFromEdit;
begin
  DeleteFile(Edit1.Text + '\x.tmp'); // FIRES taint-path-traversal
end;

end.
