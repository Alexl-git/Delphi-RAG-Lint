unit uOwnName;

{ pascal-style-result: a local variable spelled like the method is not its result (PREC28-B). }

interface

type
  TLogger = class
    function P(const AText: string): Integer;
    function Q(const AText: string): Integer;
  end;

implementation

function TLogger.P(const AText: string): Integer;
var
  P: PChar;
begin
  P:= PChar(AText);
  Result:= Ord(P^);
end;

function TLogger.Q(const AText: string): Integer;
begin
  Q:= Length(AText); // HIT
end;

end.
