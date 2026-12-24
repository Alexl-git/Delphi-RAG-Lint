unit uClumpPos;

{ Q2RULES fixture: ONE data clump. pLeft / pTop / pWidth / pCaption travel together through three differently named routines;
  the finding anchors at the alphabetically first one (AlphaBox), tagged EXPECT. }

interface

procedure AlphaBox(pLeft: Integer; pTop: Integer; pWidth: Integer; pCaption: string);
procedure BetaBox(pLeft: Integer; pTop: Integer; pWidth: Integer; pCaption: string; pFill: Boolean);
procedure GammaBox(pLeft: Integer; pTop: Integer; pWidth: Integer; pCaption: string);

implementation

var
  GSink: Integer;

procedure AlphaBox(pLeft: Integer; pTop: Integer; pWidth: Integer; pCaption: string); // EXPECT data-clump
begin
  GSink:= pLeft + pTop + pWidth + Length(pCaption);
end;

procedure BetaBox(pLeft: Integer; pTop: Integer; pWidth: Integer; pCaption: string; pFill: Boolean);
begin
  if pFill then GSink:= pLeft - pTop - pWidth - Length(pCaption);
end;

procedure GammaBox(pLeft: Integer; pTop: Integer; pWidth: Integer; pCaption: string);
begin
  GSink:= pLeft * pTop * pWidth * Length(pCaption);
end;

end.
