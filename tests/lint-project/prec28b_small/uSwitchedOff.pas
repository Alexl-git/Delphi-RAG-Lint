{
  The checksum relies on overflow, so these must be off.
}
{$R-}
{$Q-}
unit uSwitchedOff;

{ undocumented-check-suppression: one comment explains the group of switches below it (PREC28-B). }

interface

function Sum(A, B: Integer): Integer;
function Both(A, B: Integer): Integer;

implementation

function Sum(A, B: Integer): Integer;
begin
  Result := A;
  {$Q-} Result := Result + B * Length('// HIT');
end;

function Both(A, B: Integer): Integer;
begin
  Result := A;
  {$Q-}{$R-} Result := Result + B * Length('// HIT');
end;

end.