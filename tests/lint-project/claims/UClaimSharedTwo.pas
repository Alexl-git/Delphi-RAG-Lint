unit UClaimSharedTwo;

interface

const
  SharedLimit = 20;

type
  TSharedItem = class
  end;

function SharedCount: Integer;

implementation

function SharedCount: Integer;
begin
  Result := SharedLimit;
end;

end.
