unit Fixture;

interface

type
  TBox = class
  private
  public
    N: Integer;
  strict private // a note
  public
    M: Integer;
  protected { c } public
    K: Integer;
  end;

procedure Run;

implementation

procedure Run;
var
  B: TBox;
begin
  B:= TBox.Create;
  try
    Writeln(B.N + B.M + B.K);
  finally
    B.Free;
  end;
end;

end.
