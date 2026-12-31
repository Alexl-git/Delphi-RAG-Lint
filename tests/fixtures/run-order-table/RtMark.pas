unit RtMark;

{ A unit of the program itself, for TableProbe.dpr. }

interface

var
  GMark: Integer;

implementation

initialization
  GMark:= 1;

finalization
  GMark:= 0;

end.
