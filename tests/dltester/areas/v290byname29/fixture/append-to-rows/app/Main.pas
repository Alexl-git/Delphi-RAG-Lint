// concat-in-loop: 0
unit Main;

{ TRows is an array in Types and a string in the stranger }

interface

uses
  Types;

function Numbers(ACount: Integer; const AMore: TRows): TRows;

implementation

function Numbers(ACount: Integer; const AMore: TRows): TRows;
var
  Rows: TRows;
  I: Integer;
begin
  Rows:= nil;
  for I:= 1 to ACount do Rows:= Rows + AMore;
  Result:= Rows;
end;

end.
