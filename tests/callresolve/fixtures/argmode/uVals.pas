unit uVals;

interface

type
  TBox = class
  public
    FCount: Integer;
  end;

var
  GVal: Integer;

procedure SetIt(var A: Integer);
procedure GetIt(out A: Integer);
procedure ByVal(A: Integer);

implementation

procedure SetIt(var A: Integer);
begin
  A := A + 1;
end;

procedure GetIt(out A: Integer);
begin
  A := 1;
end;

procedure ByVal(A: Integer);
begin
end;

end.
