unit Types;

interface

type
  TBox = record
    Width: Integer;
    procedure Clear;
  end;

implementation

procedure TBox.Clear;
begin
  Width:= 0;
end;

end.
