unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

function Total(A: Integer): Integer;

  function Half(B: Integer): Integer;
  begin
    Total:= 100;
    Half:= B div 2;
  end;

begin
  Total:= A;
  Writeln(Half(A));
end;

procedure Run;
begin
  Writeln(Total(4));
end;

end.
