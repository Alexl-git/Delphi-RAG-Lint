unit uPick;

interface

{$IFDEF WIRED}
type
  TPick = Integer;
{$ELSE}
{$I pick.inc}
{$ENDIF}

procedure Use(pPick: TPick);

implementation

procedure Use(pPick: TPick);
var
  N: TPick;
begin
  N := TPick(pPick);
  if N = pPick then Exit;
end;

end.
