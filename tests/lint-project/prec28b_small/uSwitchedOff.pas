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
function Long(A, B: Integer): Integer;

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

{ A long reason right above the switch is a reason too.
  Line 1 of a reason that is longer than the text the rule reads before the switch (512 bytes).
  Line 2 of a reason that is longer than the text the rule reads before the switch (512 bytes).
  Line 3 of a reason that is longer than the text the rule reads before the switch (512 bytes).
  Line 4 of a reason that is longer than the text the rule reads before the switch (512 bytes).
  Line 5 of a reason that is longer than the text the rule reads before the switch (512 bytes).
  Line 6 of a reason that is longer than the text the rule reads before the switch (512 bytes).
  Line 7 of a reason that is longer than the text the rule reads before the switch (512 bytes).
  Line 8 of a reason that is longer than the text the rule reads before the switch (512 bytes). }
{$Q-}
function Long(A, B: Integer): Integer;
begin
  Result := A * B;
end;
{$Q+}

end.