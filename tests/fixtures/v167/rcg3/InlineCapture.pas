unit InlineCapture;

interface

procedure Bad;
procedure Good;
procedure Near;

implementation

uses
  System.Threading;

procedure Use(AValue: Integer);
begin
end;

function MakeProc(AValue: Integer): TProc;
begin
  Result := procedure begin Use(AValue); end;
end;

procedure Bad;
begin
  for var I := 0 to 9 do
  begin
    var V := I;  // FIRE inline-declaration-captured-by-anonymous
    TTask.Run(procedure begin Use(V); end);
  end;
end;

procedure Good;
begin
  for var I := 0 to 9 do
  begin
    TTask.Run(MakeProc(I));
  end;
end;

procedure Near;
var
  J: Integer;
begin
  for J := 0 to 9 do
  begin
    var V := J;
    TTask.Run(procedure begin var V := 1; Use(V); end);
  end;
  for J := 0 to 9 do
  begin
    var W := J;
    TTask.Run(procedure begin Use(5); end);
    Use(W);
  end;
end;

end.
