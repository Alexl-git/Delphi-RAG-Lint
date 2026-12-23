unit UbaFp24;

interface

implementation

procedure Use(const P: array of Integer);
begin
  Writeln(P[0]);
end;

procedure ArrayElementThenWhole(W: Integer);
var
  Ps: array[0..3] of Integer;
begin
  case W of
    1, 3: Ps[0] := 1;
    2: Ps[0] := 2;
  end;
  Ps[1] := Ps[0] + 5;
  Use(Ps);
end;

function ArrayNeverWritten(W: Integer): Integer;
var
  Qs: array[0..3] of Integer;
begin
  if W > 3 then W := 3;
  Result := Qs[1] + W;
end;

function ArrayWrittenAfterRead(W: Integer): Integer;
var
  Rs: array[0..3] of Integer;
begin
  if W > 3 then Result := Rs[1];
  Rs[0] := 1;
end;

function CaseWithElse(K: Integer): Integer;
var
  X: Integer;
begin
  case K of
    1: X := 1;
    2: X := 2;
  else
    X := 0;
  end;
  Result := X + 1;
end;

function CaseNoElse(K: Integer): Integer;
var
  Y: Integer;
begin
  case K of
    1: Y := 1;
    2: Y := 2;
  end;
  Result := Y + 1;
end;

end.
