unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure One(A: Boolean; I: Integer);
begin
  if A then;
  Writeln('after if');
  while I > 5 do;
  for I:= 1 to 2 do;
  Writeln('after for');;
  case I of
    1:;
    2: Writeln('two');
  else;
  end;
  ;
end;

procedure Run;
begin
  One(True, 1);
  One(False, 2);
end;

end.
