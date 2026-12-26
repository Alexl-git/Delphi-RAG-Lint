unit uStartTool;

{ process-bare-exe-name: the command line names the program only while the application name is nil (PREC28-B). }

interface

procedure StartNamed(const AProgram: string);
procedure StartBare;

implementation

uses
  Winapi.Windows;

procedure StartNamed(const AProgram: string);
var
  Info: TStartupInfo;
  Process: TProcessInformation;
begin
  CreateProcess(PChar(AProgram), 'tool.exe /all', nil, nil, False, 0, nil, nil, Info, Process);
end;

procedure StartBare;
var
  Info: TStartupInfo;
  Process: TProcessInformation;
begin
  CreateProcess(nil, 'tool.exe /all', nil, nil, False, 0, nil, nil, Info, Process); // HIT
end;

end.
