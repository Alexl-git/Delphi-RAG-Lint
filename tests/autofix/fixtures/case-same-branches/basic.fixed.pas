unit basic;

interface

implementation

procedure Run(X: Integer; var R: Integer);
begin
  case X of
    1, 3: begin R:= 10; Inc(R); end;
    2: R:= 20;
  end;
end;

end.
