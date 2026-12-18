unit NoWid;

interface

var
  GWid: Integer;

implementation

initialization
  PWidget(@GWid)^ := 1;

end.
