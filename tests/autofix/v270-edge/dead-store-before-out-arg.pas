unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure Fill(out N: Integer);
begin
  N:= 3;
end;

procedure One(A, B: Integer);
var
  Q: Integer;
  R: Integer;
begin
  Q:= A div B;
  Fill(Q);
  R:= A;
  Fill(R);
  Writeln(Q, R);
end;

procedure Run;
begin
  One(4, 2);
  try
    One(4, 0);
  except
    on E: Exception do Writeln(E.ClassName);
  end;
end;

end.
