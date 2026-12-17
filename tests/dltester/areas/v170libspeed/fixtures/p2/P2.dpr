program P2;

{ v170 LIBSPEED fixture: another project with the same defines. It declares a routine, a variable and an
  override spelled like names the copied unit uses: its refs to them must stay the unit's own. }

{$APPTYPE CONSOLE}

uses
  SeedLib;

type
  TMine = class(TSeedBase)
  public
    procedure Add(A: Integer); override;
  end;

var
  Total: Integer;
  M: TMine;

function Twice(A: Integer): Integer;
begin
  Result:= A * 4;
end;

procedure TMine.Add(A: Integer);
begin
  inherited Add(Twice(A));
end;

begin
  M:= TMine.Create;
  M.Run;
  Total:= M.Total;
end.