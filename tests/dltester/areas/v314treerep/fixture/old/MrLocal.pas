unit MrLocal;

interface

type
  TSum = class
  private
    Total: Integer;
  public
    procedure Go;
  end;

implementation

procedure TSum.Go;
begin
  Total:= 1; // local_name
end;

end.
