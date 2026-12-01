unit uClumpPos;

{ Q2RULES fixture: ONE data clump. pLeft / pTop / pWidth travel together through three differently named routines;
  the finding anchors at the alphabetically first one (AlphaBox), tagged EXPECT. }

interface

procedure AlphaBox(pLeft: Integer; pTop: Integer; pWidth: Integer);
procedure BetaBox(pLeft: Integer; pTop: Integer; pWidth: Integer; pFill: Boolean);
procedure GammaBox(pLeft: Integer; pTop: Integer; pWidth: Integer);

implementation

var
  GSink: Integer;

procedure AlphaBox(pLeft: Integer; pTop: Integer; pWidth: Integer); // EXPECT data-clump
begin
  GSink:= pLeft + pTop + pWidth;
end;

procedure BetaBox(pLeft: Integer; pTop: Integer; pWidth: Integer; pFill: Boolean);
begin
  if pFill then GSink:= pLeft - pTop - pWidth;
end;

procedure GammaBox(pLeft: Integer; pTop: Integer; pWidth: Integer);
begin
  GSink:= pLeft * pTop * pWidth;
end;

end.
