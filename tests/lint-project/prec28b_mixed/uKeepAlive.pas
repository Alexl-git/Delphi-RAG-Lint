unit uKeepAlive;

{ write-only-local: an interface local that copies a name holds the reference (PREC28-B). }

interface

procedure Run(const AConnection: IInterface; ACount: Integer);

implementation

procedure Run(const AConnection: IInterface; ACount: Integer);
var
  Keep : IInterface;
  Total: Integer; // HIT
begin
  Keep:= AConnection;
  Total:= ACount + 1;
  Writeln(ACount);
end;

end.