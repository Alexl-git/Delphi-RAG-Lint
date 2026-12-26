unit uResultUser;

{ Calls of uResult from another unit, also outside a routine. }

interface

implementation

uses
  uResult;

procedure Work;
begin
  uResult.FromOtherUnit;
  FromOtherUnit;
end;

initialization
  FromOtherUnit;
  Work;

end.