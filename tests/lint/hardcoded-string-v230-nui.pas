unit HardcodedStringV230Nui;

{ v230 HARDSTR23: a unit with no UI unit in uses (CLI help text, library message) raises no hardcoded-string. }

interface

procedure Work(AName: string);

implementation

uses
  System.SysUtils;

procedure Work(AName: string);
begin
  Writer.WriteLn('Usage: tool needs two arguments here');
  raise Exception.Create('Cannot open the requested file');
  ShowMessage('Please choose a folder first');
end;

end.