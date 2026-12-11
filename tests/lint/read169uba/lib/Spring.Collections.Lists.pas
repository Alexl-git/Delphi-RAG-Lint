unit Spring.Collections.Lists;

interface

type
  TList<T> = class(TObject)
  public
    procedure Add(out Value: T);
  end;

implementation

procedure TList<T>.Add(out Value: T);
begin
  Value := Default(T);
end;

end.