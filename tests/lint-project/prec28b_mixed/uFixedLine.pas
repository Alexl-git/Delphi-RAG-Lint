unit uFixedLine;

{ unsafe-shellexecute: a command line that is one literal in a variable is not built at run time (PREC28-B). }

interface

procedure StartFixed;
procedure StartBuilt(const AFile: string);

implementation

uses
  Winapi.Windows;

procedure StartFixed;
var
  Line: string;
  Info: TStartupInfo;
  Process: TProcessInformation;
begin
  Line := 'C:\Tools\tool.exe /all';
  UniqueString(Line);
  CreateProcess(nil, PChar(Line), nil, nil, False, 0, nil, nil, Info, Process);
end;

procedure StartBuilt(const AFile: string);
var
  Line: string;
  Info: TStartupInfo;
  Process: TProcessInformation;
begin
  Line := 'C:\Tools\tool.exe ' + AFile;
  CreateProcess(nil, PChar(Line), nil, nil, False, 0, nil, nil, Info, Process); // HIT
end;

end.
