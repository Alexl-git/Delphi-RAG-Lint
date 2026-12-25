unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

var
  Calls: Integer;

function Turn: Boolean;
begin
  Inc(Calls);
  Result:= Calls = 2;
end;

procedure One(I: Integer);
begin
  if I = 1 then Writeln('one')
  else if I = 2 then Writeln('two')
  else if I = 1 then Writeln('one again')
  else Writeln('other');
  Calls:= 0;
  if Turn then Writeln('first')
  else if Turn then Writeln('second')
  else Writeln('none');
end;

procedure Run;
begin
  One(1);
  One(2);
  One(MaxInt);
end;

end.
