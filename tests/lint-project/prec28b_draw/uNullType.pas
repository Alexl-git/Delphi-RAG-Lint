unit uNullType;

{ PREC28-B: found when 20 findings of the rule were read again over all code bases. }

interface

uses
  System.Variants;

type
  Null = interface end;

function IsNothing(const AValue: Variant): Boolean;

implementation

function IsNothing(const AValue: Variant): Boolean;
begin
  Result := AValue = System.Variants.Null;  // HIT
end;

end.
