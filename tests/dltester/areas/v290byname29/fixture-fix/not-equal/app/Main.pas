// nonminimal-bool: 1
unit Main;

{ TMoney is a number in Types; in the stranger it is a record, whose operators could differ }

interface

uses
  Types;

function Differs(A, B: TMoney): Boolean;

implementation

function Differs(A, B: TMoney): Boolean;
begin
  Result:= not (A = B);
end;

end.
