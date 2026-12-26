// contradictory-condition: 1
unit Main;

{ grLow and grHigh are values of the enum of Types; the grHigh of the stranger is a function. }

interface

uses
  Types;

function IsOdd(pGrade: TGrade): Boolean;

implementation

function IsOdd(pGrade: TGrade): Boolean;
begin
  Result:= (pGrade = grLow) and (pGrade = grHigh);
end;

end.
