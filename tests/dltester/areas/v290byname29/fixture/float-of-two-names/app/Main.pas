// float-equality-comparison: 1
unit Main;

{ TMoney is a Double in Types and a record in the stranger }

interface

uses
  Types;

function IsDone(A, B: TMoney): Boolean;

implementation

function IsDone(A, B: TMoney): Boolean;
var
  Rest: TMoney;
begin
  Rest:= A / 3 - B;
  Result:= Rest = A * 0.1;
end;

end.
