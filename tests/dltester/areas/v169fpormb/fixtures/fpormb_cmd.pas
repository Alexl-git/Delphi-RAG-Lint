unit fpormb_cmd;

// Fixture for lane v169 FPORM-B, CWE-78 owner ruling 2026-12-14: FileExists(Path) is NOT a
// sanitiser for taint-command-injection. A file that exists can still be the wrong program,
// and the guard does not touch the argument text at all.
//   RunIfExists -- ParamStr -> FileExists guard -> CreateProcess  -> FLAGGED (the finding stays)
//   RunNumber   -- ParamStr -> StrToInt (a real sanitiser)         -> NOT flagged (control)

interface

procedure RunIfExists;
procedure RunNumber;

implementation

uses
  Windows, SysUtils;

procedure RunIfExists;
var
  SI: TStartupInfo;
  PI: TProcessInformation;
  Exe: string;
begin
  Exe := ParamStr(1);
  if not FileExists(Exe) then Exit;
  CreateProcess(nil, PChar(Exe), nil, nil, False, 0, nil, nil, SI, PI);
end;

procedure RunNumber;
var
  SI: TStartupInfo;
  PI: TProcessInformation;
begin
  CreateProcess(nil, PChar('tool.exe ' + IntToStr(StrToInt(ParamStr(1)))), nil, nil, False, 0, nil, nil, SI, PI);
end;

end.
