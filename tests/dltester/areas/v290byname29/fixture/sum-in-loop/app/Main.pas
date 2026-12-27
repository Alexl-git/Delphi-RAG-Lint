// concat-in-loop: 0
unit Main;

{ TSum is a number in Types and a string in the stranger }

interface

uses
  Types;

function Total(ACount: Integer): TSum;

implementation

function Total(ACount: Integer): TSum;
var
  Sum, I: TSum;
begin
  Sum:= 0;
  for I:= 1 to ACount do Sum:= Sum + I;
  Result:= Sum;
end;

end.
