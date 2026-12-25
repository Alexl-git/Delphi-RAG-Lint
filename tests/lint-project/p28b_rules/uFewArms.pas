unit uFewArms;

interface

function OneLabel(pMsg: Integer): Integer;
function TwoLabels(pMsg: Integer): Integer;

implementation

function OneLabel(pMsg: Integer): Integer;
begin
  Result := 0;
  case pMsg of // HIT
    12: Result := 1;
  end;
end;

function TwoLabels(pMsg: Integer): Integer;
begin
  Result := 0;
  case pMsg of
    12, 15: Result := 1;
  end;
end;

end.
