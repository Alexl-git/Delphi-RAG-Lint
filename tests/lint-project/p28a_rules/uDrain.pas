unit uDrain;

interface

function Step(pLimit: Integer): Boolean;
procedure Drain(var pBusy: Boolean);

implementation

function Step(pLimit: Integer): Boolean;
begin
  Result := Random(pLimit) > 1;
end;

procedure Drain(var pBusy: Boolean);
begin
  while Step(9) do
    ;
  while pBusy do ; // HIT
  while Step(5) do; // HIT
    pBusy := False;
end;

end.
