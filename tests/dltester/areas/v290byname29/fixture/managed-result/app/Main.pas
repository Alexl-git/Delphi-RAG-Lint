// function-result-not-set: 0
unit Main;

{ TName is a string in Types and a number in the stranger }

interface

uses
  Types;

function NameOf(ANumber: Integer): TName;

implementation

function NameOf(ANumber: Integer): TName;
begin
  if ANumber > 0 then Result:= 'x';
end;

end.
