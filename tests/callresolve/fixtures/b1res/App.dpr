program App;

uses
  uP in 'uP.pas';

const
  COne: TPoint2 = (Alpha: 1);

var
  GRun: TRun;
  X: Integer;

begin
  X := COne.Alpha; // P1
  GRun.Go; // P2
  X := GLib.Alpha; // P3
  Application.Run; // N1
  if X > 0 then
    Exit;
end.
