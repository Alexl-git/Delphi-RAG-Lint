unit RpUnit;

{ refactor-preview/1 fixture (2.1 F01): one target per wired verb. }

interface

type
  TRpColor = (rcRed, rcGreen, rcBlue);

  TRpPoint = record
    X: Integer;
    Y: Integer;
  end;

procedure RpRun;
procedure RpDead;
function RpOldName(pValue: Integer): Integer;

implementation

procedure RpDead;
begin
  Writeln('never called');
end;

function RpOldName(pValue: Integer): Integer;
begin
  Result:= pValue * 2;
end;

procedure RpRun;
var
  P: TRpPoint;
  Total: Integer;
begin
  Total:= 0;
  Total:= Total + 1;
  Total:= Total + 2;
  with P do
  begin
    X:= Total;
    Y:= RpOldName(X);
  end;
  Writeln(P.X + P.Y);
end;

end.