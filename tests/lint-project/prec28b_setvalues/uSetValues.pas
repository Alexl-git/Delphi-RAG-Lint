unit uSetValues;

{ unit-missing-from-uses: the values of a set over a nameless enumeration belong to this unit (PREC28-B). }

interface

type
  TSeparators = set of (sdComma, sdQuote,
    sdBreak);

function Known(const ASet: TSeparators): Boolean;
function Limit: Integer;

implementation

function Known(const ASet: TSeparators): Boolean;
begin
  Result := (sdComma in ASet) or (sdBreak in ASet);
end;

function Limit: Integer;
begin
  Result := MAX_SEPARATORS; // HIT
end;

end.
