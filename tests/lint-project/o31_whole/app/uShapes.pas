unit uShapes;

interface

procedure Table(X: Integer; var R: Integer);
function OldWay(A: Integer): Boolean;

implementation

{ one short statement per arm is a table; that two rows agree says nothing }
procedure Table(X: Integer; var R: Integer);
begin
  case X of
    1: R := 10;
    2: R := 20;
    3: R := 10; // OK case-same-branches
    4:
      R := 20; // OK case-same-branches
  end;
  case X of
    1:
      begin
        R := 10;
        Inc(R);
      end;
    2: R := 5;
    3: // HIT case-same-branches
      begin
        R := 10;
        Inc(R);
      end;
  end;
end;

{ this is not a unit for Delphi 13, whatever this comment says }
function OldWay(A: Integer): Boolean;
begin
  Result := not (A in [1, 2]); // OK nonminimal-bool
  if not (A = 3) then Result := False; // HIT nonminimal-bool
end;

end.