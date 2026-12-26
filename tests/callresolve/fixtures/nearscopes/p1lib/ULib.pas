unit ULib;

interface

type
  TCash = record
    Cents: Integer;
    class operator Equal(const A, B: TCash): Boolean;
  end;

  TPlainRec = record
    X: Integer;
  end;

var
  GCompared: Integer;

implementation

class operator TCash.Equal(const A, B: TCash): Boolean;
begin
  Inc(GCompared);
  Result:= A.Cents = B.Cents;
end;

end.