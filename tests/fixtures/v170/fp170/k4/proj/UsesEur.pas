unit UsesEur;

{ FP170 K4 fixture, control: a unit that uses both Eur and LibWin -- Eur is listed last, so TVerInfo is Eur's. }

interface

uses
  LibWin, Eur;

var
  GEur: TVerInfo;

implementation

initialization
  GEur.dwBuild:= 4;

end.