unit uArrayMake;

{ object-leak: the constructor of a dynamic array type makes no object (PREC28-B). }

interface

type
  TMarks = array of Byte;
  TPen = class
    Width: Integer;
  end;

function FirstMark: Byte;
function PenWidth: Integer;

implementation

function FirstMark: Byte;
var
  Marks: TMarks;
begin
  Marks := TMarks.Create(32, 32);
  Result := Marks[0];
end;

function PenWidth: Integer;
var
  Pen: TPen;
begin
  Pen := TPen.Create; // HIT
  Result := Pen.Width;
end;

end.
