unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils, System.Math;

procedure One(A, B: Integer; X, Y: Double);
var
  M: Integer;
  D: Double;
begin
  if A < B then M:= A else M:= B;
  if X < Y then D:= X else D:= Y;
  Writeln(M, ' ', D:0:1);
end;

procedure Run;
begin
  One(Low(Integer), MaxInt, 1, 2);
  One(3, 3, NaN, 1);
  One(4, 3, 1, NaN);
end;

end.
