unit NoAd;

interface

procedure Cast(P: Pointer);

implementation

procedure Cast(P: Pointer);
var
  W: Cardinal;
  S: Pointer;
begin
  W := LongWord(P);
  S := PWideChar(P);
end;

end.
