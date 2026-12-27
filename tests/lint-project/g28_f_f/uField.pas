unit uField;

interface

type
  TBox = class
  private
    FLabel: string;
    FSize: Integer;
  public
    function Size: Integer;
  end;

implementation

function TBox.Size: Integer;
begin
  Result := FSize;
end;

end.
