unit UClaimAmbiguous;

interface

function Mixed: Integer;

implementation

uses
  UClaimSharedOne, UClaimSharedTwo;

function Mixed: Integer;
var
  Item: TSharedItem; // HITX name-in-several-units ambiguous-unit-reference
begin
  Item := nil;
  Result := SharedLimit; // HITX name-in-several-units ambiguous-unit-reference
  if Item = nil then
    Inc(Result, SharedCount); // HITX name-in-several-units ambiguous-unit-reference
  Inc(Result, UClaimSharedOne.SharedLimit); // OK name-in-several-units
end;

end.
