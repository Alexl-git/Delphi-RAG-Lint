program SlowEngine;

{ Stands as drag-lint.exe beside a program under test: says a line ten times a second for ten seconds, whatever its arguments are, and ends with 0.
  It ends at once when nobody reads it any more. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows,
  System.SysUtils;

const
  LINES = 100;
  PAUSE_MS = 100;

begin
  for var I: Integer:= 1 to LINES do
  begin
    var Line: AnsiString:= AnsiString(Format('line %d'#13#10, [I]));
    var Done: DWORD;
    if not WriteFile(GetStdHandle(STD_OUTPUT_HANDLE), PAnsiChar(Line)^, Length(Line), Done, nil) then Break;
    Sleep(PAUSE_MS);
  end;
end.
