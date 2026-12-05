unit RcfUnit;

{ empty-declaration-section autofix: an empty visibility section whose keyword stands alone on its line is deleted }

interface

procedure RunAll;

implementation

type
  TBox = class
  private
  public
    V: Integer;
  strict private
  end;

procedure RunAll;
var
  B: TBox;
begin
  B := TBox.Create;
  try
    B.V := 1;
    Writeln(B.V);
  finally
    B.Free;
  end;
end;

end.