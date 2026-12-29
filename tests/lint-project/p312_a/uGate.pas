unit uGate;

interface

type
  TGate = record
    FCount: Integer;
    procedure Enter;
    function Next: Integer;
  end;

implementation

procedure TGate.Enter;
begin
  Inc(FCount);
end;

function TGate.Next: Integer;
begin
  Inc(FCount);
  Result := FCount;
end;

end.
