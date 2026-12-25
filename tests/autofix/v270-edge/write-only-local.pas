unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure One(A, B: Integer; const S: string);
var
  Q: Integer;
  P: Boolean;
begin
  Q:= A div B;
  P:= S = 'x';
  Writeln('after');
end;

procedure Run;
begin
  One(4, 2, 'x');
  try
    One(4, 0, '');
  except
    on E: Exception do Writeln(E.ClassName);
  end;
end;

end.
