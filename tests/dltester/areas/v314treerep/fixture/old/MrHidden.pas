unit MrHidden;

interface

uses LibD, LibE;

var
  Note: TNote; // generic_name

implementation

function Bend: Integer;
begin
  Result:= Tilt(1); // hidden_routine
end;

end.
