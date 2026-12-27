// index-possibly-out-of-range: 0
unit Main;

{ Print takes the index by value in Types and by reference in the stranger }

interface

uses
  Types;

procedure CountRuns(const ANames: TArray<string>);

implementation

procedure CountRuns(const ANames: TArray<string>);
var
  I, J: Integer;
begin
  I:= 0;
  while I <= High(ANames) do
  begin
    Print(I);
    J:= I;
    while (J <= High(ANames)) and (ANames[J] = ANames[I]) do Inc(J);
    Print(J);
    I:= J;
  end;
end;

end.
