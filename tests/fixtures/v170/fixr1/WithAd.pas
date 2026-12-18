unit WithAd;

interface

uses
  AdUnit;

procedure CastUsed(P: Pointer);

implementation

procedure CastUsed(P: Pointer);
var
  W: Cardinal;
  S: Pointer;
begin
  W := LongWord(P);
  S := PWideChar(P);
end;

end.
