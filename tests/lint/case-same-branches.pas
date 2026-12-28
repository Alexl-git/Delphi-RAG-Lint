unit CaseSameBranches;

interface

implementation

procedure P(X: Integer; var R: Integer);
begin
  case X of
    1: begin R:= 10; Inc(R); end;
    2: R:= 20;
    3: begin R:= 10; Inc(R); end;
  end;
  case X of
    1, 2, 4: R:= 5;
    3: R:= 5;
  end;
  case X of
    1: begin R:= 1; Inc(R); end;
    2: begin R:= 1;  Inc(R); end;
  end;
  case X of
    1: ;
    2: ;
  end;
  case X of
    1: R:= 1;
  else
    R:= 2;
  end;
end;

end.
