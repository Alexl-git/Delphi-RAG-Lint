unit FrSame;

interface

type
  TAlpha = class
  public
    Size: Integer;
  end;

  TBeta = class
  public
    Size: Integer;
  end;

  TBox = class
  public
    A: TAlpha;
    B: TBeta;
    function GetA: TAlpha;
  end;

procedure UseSame(pBox: TBox);

implementation

function TBox.GetA: TAlpha;
begin
  Result := A;
end;

procedure UseSame(pBox: TBox);
var
  N: Integer;
begin
  N := pBox.A.Size;
  N := pBox.GetA.Size;
  var LN := TBeta.Create;
  N := LN.Size;
  with pBox.B do
    N := Size;
  var LB := pBox.B;
  N := LB.Size;
  var LA := pBox.GetA;
  N := LA.Size;
end;

end.
