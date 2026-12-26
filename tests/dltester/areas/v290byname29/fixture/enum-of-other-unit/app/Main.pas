// enum-ordinal-cast: 1
unit Main;

{ TGrade is the enum of Types; the stranger has another of that name. }

interface

uses
  Types;

function IsHigh(pGrade: TGrade): Boolean;

implementation

function IsHigh(pGrade: TGrade): Boolean;
begin
  Result:= Ord(pGrade) = 2;
end;

end.
