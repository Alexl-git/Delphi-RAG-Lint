unit rename;

interface

type
  TChild = class
  private
    FTotal: Integer;
  public
    procedure Calc(pLeft, pRight: Integer);
  end;

implementation

procedure TChild.Calc(pA, pB: Integer);
begin
  FTotal:= pA + pB;
  if pA > 0 then
    FTotal:= pA * 2;
end;

end.
