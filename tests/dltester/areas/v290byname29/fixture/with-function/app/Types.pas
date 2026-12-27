unit Types;

interface

type
  TBox = class
    Width: Integer;
  end;

function CurrentBox: TBox;

implementation

function CurrentBox: TBox;
begin
  Result:= TBox.Create;
end;

end.
