unit uPurBase;

interface

type
  TPurBase = class
  private
    FSeen: Integer;
  public
    function Seen: Integer;
  end;

implementation

function TPurBase.Seen: Integer;
begin
  Result := FSeen;
end;

end.