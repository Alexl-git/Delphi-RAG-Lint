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

{ SeedOther's ScaleOf is called by the copied unit: a project routine of the name makes that ref undecided,
  so a seed written by P1 must not keep its library binding here (S3's polarity:
  DRAGLINT_TEST_SCOPE_NO_NAMES=1 turns S3 red) }
function ScaleOf(A: Integer): Integer;
begin
  Result:= Twice(A);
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