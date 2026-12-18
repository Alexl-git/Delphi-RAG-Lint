unit UseSpr;

interface

uses
  Spr;

var
  GVal: Int64;

implementation

initialization
  PInt64(@GVal)^ := 1;

end.
