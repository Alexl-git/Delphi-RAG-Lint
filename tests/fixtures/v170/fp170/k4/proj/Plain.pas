unit Plain;

{ FP170 K4 fixture, control: TOwnOnly is declared once, in Eur's interface, and in no library -- the one global
  match keeps binding (K2 P3 policy). }

interface

var
  GOwn: TOwnOnly;

implementation

initialization
  GOwn.dwOwn:= 5;

end.