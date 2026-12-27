unit uNeverSet;

interface

type
  TOwnerOfIt = class
  private
    FLimit: Integer; // HIT referenced-never-set
  public
    function Over(AValue: Integer): Boolean;
  end;

procedure Probe(AOther: TOwnerOfIt);

implementation

function TOwnerOfIt.Over(AValue: Integer): Boolean;
begin
  Result := AValue > FLimit;
end;

procedure Probe(AOther: TOwnerOfIt);
begin
  Writeln(AOther.FLimit);
end;

end.
