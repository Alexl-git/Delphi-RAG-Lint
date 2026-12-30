unit MrHidden;

interface

uses LibE, LibD, MrGeneric;

var
  Note: TNote; // generic_name

implementation

function Bend: Integer;
begin
  Result:= Tilt(1); // hidden_routine
end;

end.
