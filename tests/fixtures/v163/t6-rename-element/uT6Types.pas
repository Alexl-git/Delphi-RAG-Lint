unit uT6Types;

interface

type
  TFoo = class(TObject)
  public
    X: Integer;
  end;

  TBar = class(TObject)
  public
    X: Integer;
  end;

  TGList<T> = class(TObject)
  private
    function GetItem(I: Integer): T;
  public
    property Items[I: Integer]: T read GetItem; default;
  end;

implementation

function TGList<T>.GetItem(I: Integer): T;
begin
  Result := Default(T);
end;

end.