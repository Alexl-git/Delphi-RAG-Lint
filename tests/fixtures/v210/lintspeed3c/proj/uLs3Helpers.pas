unit uLs3Helpers;

{ 2.1 lane N27 (LINTSPEED3C): the routines the worker of uLs3Worker calls. Ls3Paint touches a
  label, Ls3Stop ends the process, Ls3Relay reaches Ls3Stop, Ls3Count and Ls3Plain touch neither. }

interface

uses
  uLs3Lib;

var
  Ls3Label: TLabel;
  Ls3Total: Integer;

procedure Ls3Paint;
procedure Ls3Count;
procedure Ls3Stop;
procedure Ls3Relay;
procedure Ls3Plain;

implementation

procedure Ls3Paint;
begin
  Ls3Label.Caption:= 'busy';
end;

procedure Ls3Count;
begin
  Inc(Ls3Total);
end;

procedure Ls3Stop;
begin
  Halt;
end;

procedure Ls3Relay;
begin
  Ls3Stop;
end;

procedure Ls3Plain;
begin
  Ls3Total:= 0;
end;

end.
