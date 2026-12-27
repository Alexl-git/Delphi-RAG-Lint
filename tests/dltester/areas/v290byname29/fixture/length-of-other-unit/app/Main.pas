// index-possibly-out-of-range: 0
unit Main;

{ Captions gives three texts in Types and an unknown number in the stranger }

interface

uses
  Types;

const
  Widths: array[0..2] of Integer = (1, 2, 3);

procedure Show;

implementation

procedure Show;
var
  Names: TArray<string>;
  I, Sum: Integer;
begin
  Sum:= 0;
  Names:= Captions;
  for I:= 0 to High(Names) do Sum:= Sum + Widths[I];
  Writeln(Sum);
end;

end.
