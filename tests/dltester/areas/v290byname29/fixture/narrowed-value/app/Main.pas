// assignment-narrows: 1
unit Main;

{ TTotal is a 64 bit number in Types and a small one in the stranger. }

interface

uses
  Types;

function Half(pTotal: TTotal): Integer;

implementation

function Half(pTotal: TTotal): Integer;
var
  Count: Integer;
begin
  Count:= pTotal;
  Result:= Count div 2;
end;

end.
