unit ArrayHelper;

interface

type
  TArrayHelper = class helper for TArray
  public
    procedure Add(var X: Integer);
  end;

implementation

procedure TArrayHelper.Add(var X: Integer);
begin
  X := 1;
end;

end.