unit XBase;

interface

type
  TXBase = class
  public
    function One: Integer;
  end;

implementation

function TXBase.One: Integer;
begin
  Result := 1;
end;

end.