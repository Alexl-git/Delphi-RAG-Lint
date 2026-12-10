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

procedure TChild.Calc(pLeft, pRight: Integer);
begin
  FTotal:= pLeft + pRight;
  if pLeft > 0 then
    FTotal:= pLeft * 2;
end;

end.
