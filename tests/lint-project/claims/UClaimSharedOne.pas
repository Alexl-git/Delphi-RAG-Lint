unit UClaimSharedOne;

interface

const
  SharedLimit = 10;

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
