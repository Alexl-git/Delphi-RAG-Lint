unit XHelp;

interface

type
  TXHelp = class
  public
    function Twice(N: Integer): Integer;
  end;

implementation

function TXHelp.Twice(N: Integer): Integer;
begin
  Result := N * 2;
end;

end.