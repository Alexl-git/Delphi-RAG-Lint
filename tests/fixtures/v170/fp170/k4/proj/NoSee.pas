unit NoSee;

{ FP170 K4 fixture: THidden is declared only in Eur's implementation section, which no other unit sees. }

interface

var
  GHid: THidden;

implementation

initialization
  GHid.dwSecret:= 3;

end.